using System.Reflection;

namespace SFW;

internal static class BuildInfo
{
    private static readonly Assembly Assembly = typeof(BuildInfo).Assembly;
    internal static readonly string Version = Assembly.GetCustomAttribute<AssemblyInformationalVersionAttribute>()!.InformationalVersion;
    internal static readonly string Build = Assembly.GetName().Version!.ToString();

    internal static bool HasForkSuffix(string version) => TryStripForkSuffix(version, out _);

    internal static bool IsPrereleaseVersion(string version)
    {
        var core = NormalizeBaseVersion(version);
        if (TryStripForkSuffix(core, out var stripped)) core = stripped;
        return core.Contains('-');
    }

    private static string NormalizeBaseVersion(string version)
    {
        var core = version.Trim();
        if (core.StartsWith('v') || core.StartsWith('V')) core = core[1..];
        var plus = core.IndexOf('+');
        if (plus >= 0) core = core[..plus];
        return core;
    }

    private static bool TryStripForkSuffix(string version, out string baseVersion)
    {
        const string marker = "-xuzhimo";
        var core = NormalizeBaseVersion(version);
        var suffix = core.LastIndexOf(marker, StringComparison.Ordinal);
        if (suffix > 0)
        {
            var rest = core[(suffix + marker.Length)..];
            if (rest.Length == 0 || (rest.Length > 1 && rest[0] == '.' && AllAsciiDigits(rest[1..])))
            {
                baseVersion = core[..suffix];
                return true;
            }
        }
        baseVersion = core;
        return false;
    }

    private static bool AllAsciiDigits(string text)
    {
        foreach (var ch in text)
        {
            if (ch < '0' || ch > '9') return false;
        }
        return text.Length > 0;
    }
}
