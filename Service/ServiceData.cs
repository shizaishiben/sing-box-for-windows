using System.Security.AccessControl;
using System.Security.Principal;
using System.Text.Json;
using Microsoft.Win32;
using SFW.Services;

namespace SFW.Service;

internal static class ServiceData
{
    private const string LegacyDaemonSid = "S-1-5-80-2433506276-3807105883-3880193492-2041583646-3691748183";
    private const string SettingsFile = "settings.json";
    private const string LegacySettingsFile = "security.json";
    private const string InstallKey = @"HKEY_LOCAL_MACHINE\SOFTWARE\xuzhimo\sing-box";
    private const string OfficialInstallKey = @"SOFTWARE\SagerNet\sing-box";
    private static readonly string[] OfficialProductKeys =
    [
        @"SOFTWARE\b04debae-1e49-5a92-ae01-360bcd3e85c5",
        @"SOFTWARE\b6d2f0ca-087a-57c9-83bc-d950658cb858",
    ];

    internal static string InstalledRoot
    {
        get => Registry.GetValue(InstallKey, "DaemonDataDirectory", null)
            as string ?? Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData), WindowsService.DataDirectoryName);
        set
        {
            AssertNotOfficialPath(value);
            Registry.SetValue(InstallKey, "DaemonDataDirectory", value);
        }
    }

    internal static bool OverlapsOfficialPath(string? path)
    {
        if (string.IsNullOrWhiteSpace(path) || !Path.IsPathRooted(path)) return false;
        var candidate = NormalizePath(path);
        foreach (var official in GetProtectedOfficialPaths())
        {
            if (PathsOverlap(candidate, official)) return true;
        }
        return false;
    }

    internal static void AssertNotOfficialPath(string? path)
    {
        if (string.IsNullOrWhiteSpace(path)) return;
        var candidate = NormalizePath(path);
        foreach (var official in GetProtectedOfficialPaths())
        {
            if (PathsOverlap(candidate, official))
                throw new InvalidOperationException($"The directory overlaps an official sing-box installation: {official}");
        }
    }

    private static string NormalizePath(string path) =>
        Path.GetFullPath(path).TrimEnd(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar);

    private static bool PathsOverlap(string first, string second) =>
        first.Equals(second, StringComparison.OrdinalIgnoreCase) ||
        first.StartsWith(second + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase) ||
        second.StartsWith(first + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase);

    private static List<string> GetProtectedOfficialPaths()
    {
        var paths = new List<string>();
        void Add(string? candidate)
        {
            if (string.IsNullOrWhiteSpace(candidate) || !Path.IsPathRooted(candidate)) return;
            try { paths.Add(NormalizePath(candidate)); }
            catch { }
        }
        var programData = Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData);
        var programFiles = !string.IsNullOrWhiteSpace(Environment.GetEnvironmentVariable("ProgramW6432"))
            ? Environment.GetEnvironmentVariable("ProgramW6432")!
            : Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles);
        Add(Path.Combine(programData, "sing-box-daemon"));
        Add(Path.Combine(programData, "sing-box"));
        Add(Path.Combine(programData, "sing-box-windows"));
        Add(Path.Combine(programFiles, "sing-box"));
        Add(Path.Combine(programFiles, "SFW.Service"));
        foreach (var view in new[] { RegistryView.Registry64, RegistryView.Registry32 })
        {
            using var hklm = RegistryKey.OpenBaseKey(RegistryHive.LocalMachine, view);
            using var layout = hklm.OpenSubKey(OfficialInstallKey);
            if (layout != null)
            {
                Add(layout.GetValue("DaemonDataDirectory") as string);
                Add(layout.GetValue("ApplicationDataDirectory") as string);
            }
            foreach (var productKey in OfficialProductKeys)
            {
                using var product = hklm.OpenSubKey(productKey);
                Add(product?.GetValue("InstallLocation") as string);
            }
        }
        return paths;
    }

    internal static void SetInsecureMode(bool enabled)
    {
        using var identity = WindowsIdentity.GetCurrent();
        if (!new WindowsPrincipal(identity).IsInRole(WindowsBuiltInRole.Administrator) || !WindowsService.IsInstalled)
        {
            throw new UnauthorizedAccessException();
        }
        var rootPath = InstalledRoot;
        AssertNotOfficialPath(rootPath);
        var root = new DirectoryInfo(rootPath);
        ValidateDirectory(root);
        var temporary = Path.Combine(root.FullName, Path.GetRandomFileName());
        try
        {
            using (var file = new FileStream(temporary, FileMode.CreateNew, FileAccess.Write, FileShare.None))
            {
                file.Write(enabled ? """{"insecure_mode_enabled":true}"""u8 : """{"insecure_mode_enabled":false}"""u8);
            }
            File.Move(temporary, Path.Combine(root.FullName, SettingsFile), overwrite: true);
        }
        finally { File.Delete(temporary); }
    }

    internal static string Prepare(string[] startup)
    {
        var root = startup.Length > 0 ? startup[0] : InstalledRoot;
        AssertNotOfficialPath(root);
        var security = new DirectorySecurity();
        security.SetSecurityDescriptorSddlForm("O:SYD:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)");
        var dataRoot = new DirectoryInfo(root);
        dataRoot.Create(security);
        var owner = LegacyOwner(dataRoot.FullName);
        var repaired = startup.Length > 0 && owner != null && RepairLegacyAccess(dataRoot, owner);
        ValidateDirectory(dataRoot);
        if (startup is [_, "--migrate", var previousRoot] && (repaired || !TrustedSource(new DirectoryInfo(previousRoot))))
        {
            File.Delete(Path.Combine(dataRoot.FullName, SettingsFile));
            File.Delete(Path.Combine(dataRoot.FullName, LegacySettingsFile));
        }
        return dataRoot.FullName;
    }

    private static string? LegacyOwner(string root)
    {
        var path = Path.Combine(root, "owner.json");
        if (!File.Exists(path)) return null;
        using var owner = JsonDocument.Parse(File.ReadAllBytes(path));
        return owner.RootElement.GetProperty("user_id").GetString();
    }

    private static bool RepairLegacyAccess(DirectoryInfo root, string userSid)
    {
        var permissions = root.GetAccessControl(AccessControlSections.Owner | AccessControlSections.Access);
        if (!permissions.AreAccessRulesProtected || root.Attributes.HasFlag(FileAttributes.ReparsePoint) ||
            permissions.GetOwner(typeof(SecurityIdentifier)) is not SecurityIdentifier owner ||
            !owner.IsWellKnown(WellKnownSidType.LocalSystemSid)) return false;
        var rules = permissions.GetAccessRules(true, true, typeof(SecurityIdentifier));
        if (rules.Count != 4) return false;
        HashSet<string> expected = ["S-1-5-18", "S-1-5-32-544", LegacyDaemonSid, userSid];
        foreach (FileSystemAccessRule rule in rules)
        {
            if (rule.AccessControlType != AccessControlType.Allow || rule.FileSystemRights != FileSystemRights.FullControl ||
                rule.InheritanceFlags != (InheritanceFlags.ContainerInherit | InheritanceFlags.ObjectInherit) ||
                rule.PropagationFlags != PropagationFlags.None || !expected.Remove(rule.IdentityReference.Value)) return false;
        }
        permissions.PurgeAccessRules(new SecurityIdentifier(userSid));
        root.SetAccessControl(permissions);
        return true;
    }

    private static bool TrustedSource(DirectoryInfo directory)
    {
        if (!directory.Exists) return false;
        try
        {
            ValidateDirectory(directory);
            return true;
        }
        catch (UnauthorizedAccessException)
        {
            return false;
        }
    }

    private static void ValidateDirectory(DirectoryInfo directory)
    {
        var permissions = directory.GetAccessControl(AccessControlSections.Owner | AccessControlSections.Access);
        if (!permissions.AreAccessRulesProtected)
        {
            throw new UnauthorizedAccessException($"Unexpected permissions on {directory.FullName}.");
        }
        ValidatePermissions(directory, permissions);
    }

    private static void ValidatePermissions(FileSystemInfo item, FileSystemSecurity permissions)
    {
        if ((item.Attributes & FileAttributes.ReparsePoint) != 0 ||
            permissions.GetOwner(typeof(SecurityIdentifier)) is not SecurityIdentifier owner ||
            !(owner.IsWellKnown(WellKnownSidType.LocalSystemSid) ||
              item is FileInfo && owner.IsWellKnown(WellKnownSidType.BuiltinAdministratorsSid)))
        {
            throw new UnauthorizedAccessException($"Unexpected permissions on {item.FullName}.");
        }
        foreach (FileSystemAccessRule rule in permissions.GetAccessRules(true, true, typeof(SecurityIdentifier)))
        {
            var identity = (SecurityIdentifier)rule.IdentityReference;
            if (rule.AccessControlType == AccessControlType.Allow && !identity.IsWellKnown(WellKnownSidType.LocalSystemSid) &&
                !identity.IsWellKnown(WellKnownSidType.BuiltinAdministratorsSid) && identity.Value != LegacyDaemonSid)
            {
                throw new UnauthorizedAccessException($"Unexpected access to {item.FullName} for {identity.Value}.");
            }
        }
    }
}
