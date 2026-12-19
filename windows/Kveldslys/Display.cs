using System.Management;
using System.Runtime.InteropServices;

namespace Kveldslys;

internal sealed class Display : IDisposable
{
    [DllImport("Magnification.dll")] static extern bool MagInitialize();
    [DllImport("Magnification.dll")] static extern bool MagUninitialize();
    [DllImport("Magnification.dll")] static extern bool MagGetFullscreenColorEffect([Out] float[] matrix);
    [DllImport("Magnification.dll")] static extern bool MagSetFullscreenColorEffect([In] float[] matrix);

    readonly bool ready = MagInitialize();
    bool disposed;
    float[]? original, applied;
    readonly Backlight backlight = new();
    public bool Fixed { get; set; }
    public string? Error { get; private set; }

    // Magnification uses row vectors. Scale RGB output columns, preserving alpha and offsets.
    bool Apply(float[] gains)
    {
        bool neutral = gains.All(v => v == 1);
        if (neutral && original == null) return true;
        var current = new float[25];
        if (!ready || !MagGetFullscreenColorEffect(current)) return false;
        if (applied != null && !current.SequenceEqual(applied))
        {
            // Respect a new system effect instead of restoring a stale transform.
            original = applied = null;
            if (neutral) return true;
        }
        original ??= current;
        var next = (float[])original.Clone();
        for (int row = 0; row < 5; row++)
            for (int col = 0; col < 3; col++)
                next[5*row+col] *= gains[col];
        if (!next.SequenceEqual(current) && !MagSetFullscreenColorEffect(next)) return false;
        applied = next;
        if (neutral) original = applied = null;
        return true;
    }

    public void Update(Settings settings, double strength, bool poll)
    {
        Error = null;
        bool hold = strength > 0 && Fixed;
        if (!hold && !backlight.Restore()) Error = "Kunne ikke gjenopprette baklyset.";
        if (!Apply(settings.Tint.Gains(strength)))
        {
            backlight.Restore();
            Error = "Windows kunne ikke bruke fargefilteret.";
        }
        else if (hold && !backlight.Hold(poll))
        {
            Fixed = false;
            backlight.Restore();
            Error = "Skjermen støtter ikke fast baklys via WMI.";
        }
    }

    public void Dispose()
    {
        if (disposed) return;
        disposed = true;
        backlight.Restore();
        Apply([1,1,1]);
        if (ready) MagUninitialize();
    }
}

// WMI exposes brightness on supported laptop panels. Never guess an external monitor.
internal sealed class Backlight
{
    (string Id, byte Level)? saved;

    static ManagementObject? Find(string type, string? id)
    {
        using var search = new ManagementObjectSearcher(@"root\WMI", $"SELECT * FROM {type} WHERE Active=TRUE");
        using var items = search.Get();
        foreach (ManagementObject item in items)
        {
            if (id == null || (string)item["InstanceName"] == id) return item;
            item.Dispose();
        }
        return null;
    }

    static bool Set(string id, byte level)
    {
        using var methods = Find("WmiMonitorBrightnessMethods",id);
        return methods != null && Convert.ToUInt32(methods.InvokeMethod("WmiSetBrightness", [0u,level])) == 0;
    }

    public bool Hold(bool poll)
    {
        if (!poll && saved != null) return true;
        try
        {
            using var panel = Find("WmiMonitorBrightness",saved?.Id);
            if (panel == null) return false;
            byte level = (byte)panel["CurrentBrightness"];
            saved ??= ((string)panel["InstanceName"],level);
            return level == 100 || Set(saved.Value.Id,100);
        }
        catch (Exception) { return false; }
    }

    public bool Restore()
    {
        if (saved is not { } old) return true;
        try
        {
            if (!Set(old.Id,old.Level)) return false;
            saved = null;
            return true;
        }
        catch (Exception) { return false; }
    }
}
