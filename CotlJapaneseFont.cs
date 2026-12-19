using System;
using System.Collections.Generic;
using BepInEx;
using I2.Loc;
using TMPro;
using UnityEngine;
using UnityEngine.SceneManagement;

[BepInPlugin("jp.cotl.japanesefont", "CotlJapaneseFont", "1.0.0")]
public sealed class CotlJapaneseFont : BaseUnityPlugin
{
    private static FontController controller;
    private void Awake()
    {
        SceneManager.sceneLoaded += OnSceneLoaded;
    }

    // The game destroys the BepInEx manager before loading its splash screen.
    private static void OnSceneLoaded(Scene scene, LoadSceneMode mode)
    {
        if (controller) return;
        var host = new GameObject("CotlJapaneseFont");
        DontDestroyOnLoad(host);
        controller = host.AddComponent<FontController>();
    }
}

public sealed class FontController : MonoBehaviour
{
    private bool baseline, check;
    private float nextCheck, menuStart, nextRefresh;
    private TMP_FontAsset moved, predecessor;
    private int originalIndex;

    private static void Log(string message) { Debug.Log("[CotlFont] " + message); }

    private void Awake()
    {
        var args = Environment.GetCommandLineArgs();
        baseline = Array.Exists(args, s => s.Equals("-cotlFontBaseline", StringComparison.OrdinalIgnoreCase));
        check = baseline || Array.Exists(args, s => s.Equals("-cotlFontVerify", StringComparison.OrdinalIgnoreCase));
        Log("Game " + Application.version + ", Unity " + Application.unityVersion);
    }

    private void LateUpdate()
    {
        float now = Time.realtimeSinceStartup;
        if (check && now > 65)
        {
            Log("CHECK FAILED: no active Japanese menu text within 65 seconds.");
            check = false;
            Application.Quit();
            return;
        }
        if (now < nextRefresh) return;
        nextRefresh = now + 0.5f;
        var fonts = TMP_Settings.fallbackFontAssets;
        if (fonts == null || fonts.Count == 0) return;
        var jp = fonts.Find(f => f && f.name.Contains("NotoSansJP"));
        if (!jp) return;
        bool japanese = LocalizationManager.CurrentLanguageCode == "ja";
        if (!baseline && Reorder(fonts, jp, japanese))
        {
            Log(japanese ? "Japanese fallback prioritized." : "Original fallback order restored.");
            foreach (var label in FindObjectsOfType<TMP_Text>())
            {
                if (!label.isActiveAndEnabled) continue;
                label.havePropertiesChanged = true;
                label.SetAllDirty();
            }
            return;
        }
        if (!check || now < nextCheck || SceneManager.GetActiveScene().name != "Main Menu") return;
        if (menuStart == 0) menuStart = now;
        nextCheck = now + 1;
        if (now - menuStart >= 3) Inspect(fonts, jp, japanese);
    }

    // Move only JP, preserving the order of all other fonts and controller icons.
    private bool Reorder(List<TMP_FontAsset> fonts, TMP_FontAsset jp, bool japanese)
    {
        int index = fonts.IndexOf(jp);
        if (!japanese)
        {
            if (moved != jp) return false;
            fonts.RemoveAt(index);
            int previous = predecessor ? fonts.IndexOf(predecessor) : -1;
            fonts.Insert(previous >= 0 ? previous + 1 : Math.Min(originalIndex, fonts.Count), jp);
            moved = predecessor = null;
            return true;
        }
        int first = fonts.FindIndex(f => f && (f.name.Contains("NotoSansSC") ||
            f.name.Contains("NotoSansTC") || f.name.Contains("NotoSansKR")));
        if (first < 0 || first >= index) return false;
        moved = jp;
        originalIndex = index;
        predecessor = fonts[index - 1];
        fonts.RemoveAt(index);
        fonts.Insert(first, jp);
        return true;
    }

    // Only used by explicit diagnostic launches. Never record the text or save data.
    private void Inspect(List<TMP_FontAsset> fonts, TMP_FontAsset jp, bool japanese)
    {
        var counts = new Dictionary<string,int>();
        int total = 0, fromJP = 0, missed = 0;
        foreach (var label in FindObjectsOfType<TMP_Text>())
        {
            if (!label.isActiveAndEnabled || !label.font) continue;
            var info = label.textInfo;
            for (int i = 0; i < info.characterCount; i++)
            {
                var c = info.characterInfo[i];
                if (!c.isVisible || c.character < 0x4e00 || c.character > 0x9fff || !c.fontAsset) continue;
                total++;
                if (c.fontAsset == jp) fromJP++;
                else if (jp.HasCharacter((int)c.character)) missed++;
                var key = label.font.name + " -> " + c.fontAsset.name;
                if (!counts.ContainsKey(key)) counts[key] = 0;
                counts[key]++;
            }
        }
        if (total == 0) return;
        Log("Language: " + LocalizationManager.CurrentLanguage + " / " + LocalizationManager.CurrentLanguageCode);
        Log("Fallbacks: " + string.Join(", ", fonts.ConvertAll(f => f ? f.name : "null").ToArray()));
        foreach (var pair in counts) Log("Kanji: " + pair.Key + " x " + pair.Value);
        Log("Main Menu: " + fromJP + "/" + total + " kanji from JP, " + missed + " available but skipped.");
        Log(japanese && (baseline || (fromJP > 0 && missed == 0)) ? "CHECK OK" : "CHECK FAILED");
        check = false;
        Application.Quit();
    }
}
