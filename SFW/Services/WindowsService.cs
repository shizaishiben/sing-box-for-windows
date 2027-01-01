using Microsoft.Win32;

namespace SFW.Services;

internal static partial class WindowsService
{
    internal const string Name = "sing-box-windows-xuzhimo";
    internal const string Executable = "SFW.Service-xuzhimo.exe";
    internal const string DataDirectoryName = "sing-box-daemon-xuzhimo";
    internal const string CrashDumpFolder = @"%LOCALAPPDATA%\xuzhimo\SFW\crash_dumps";
    internal const string ProductRegistryKey = @"SOFTWARE\a3134e78-f42e-5b87-b700-54c78ed07b2a";
    internal static readonly string LegacyInstallDirectory = Path.Combine(
        !string.IsNullOrWhiteSpace(Environment.GetEnvironmentVariable("ProgramW6432"))
            ? Environment.GetEnvironmentVariable("ProgramW6432")!
            : Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles),
        "SFW.Service-xuzhimo");
    private static readonly string BundledExecutable = Path.Combine(AppContext.BaseDirectory, Executable);

    internal static string ImagePath => $"\"{BundledExecutable}\" run";

    internal static string LegacyImagePath => $"\"{Path.Combine(LegacyInstallDirectory, Executable)}\" run";

    internal static string? RegisteredImagePath => Registry.GetValue(
        $@"HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Services\{Name}", "ImagePath", null) as string;

    internal static bool IsInstalled => string.Equals(RegisteredImagePath, ImagePath, StringComparison.OrdinalIgnoreCase);
}
