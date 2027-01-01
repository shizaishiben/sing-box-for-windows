using System.ComponentModel;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.ServiceProcess;
using Microsoft.Win32;
using SFW.Services;

namespace SFW.Service;

internal static class Installer
{
    private static readonly TimeSpan Timeout = TimeSpan.FromSeconds(30);
    private const string LocalDumpsKey = @"SOFTWARE\Microsoft\Windows\Windows Error Reporting\LocalDumps\SFW-xuzhimo.exe";

    internal static void Install(string[] startup)
    {
        ServiceData.AssertNotOfficialPath(AppContext.BaseDirectory);
        var oldImage = WindowsService.RegisteredImagePath;
        if (oldImage != null && !IsOwnedImagePath(oldImage))
        {
            throw new InvalidOperationException("The existing sing-box-xuzhimo service belongs to another installation.");
        }
        RegisterCrashDumps();
        var wasRunning = oldImage != null && Stop();
        try
        {
            Configure(oldImage == null, WindowsService.ImagePath);
            RunSc("failure", WindowsService.Name, "reset=", "86400", "actions=", "restart/5000/restart/5000/restart/5000");
            RunSc("description", WindowsService.Name, "Privileged service for sing-box-xuzhimo");
            Start(startup);
        }
        catch
        {
            if (WindowsService.RegisteredImagePath != null)
            {
                Stop();
                if (oldImage == null) RunSc("delete", WindowsService.Name);
                else Configure(false, oldImage);
            }
            if (wasRunning) Start([]);
            throw;
        }
        var legacyDirectory = WindowsService.LegacyInstallDirectory;
        var legacyImage = WindowsService.LegacyImagePath;
        if (string.Equals(oldImage, legacyImage, StringComparison.OrdinalIgnoreCase) &&
            !string.Equals(WindowsService.ImagePath, legacyImage, StringComparison.OrdinalIgnoreCase) &&
            Directory.Exists(legacyDirectory) &&
            (File.GetAttributes(legacyDirectory) & FileAttributes.ReparsePoint) == 0)
        {
            try
            {
                Directory.Delete(legacyDirectory, recursive: true);
            }
            catch (Exception error) when (error is IOException or UnauthorizedAccessException)
            {
                Console.Error.WriteLine(error.Message);
            }
        }
    }

    internal static bool IsOwnedImagePath(string? registeredImagePath)
    {
        if (string.IsNullOrWhiteSpace(registeredImagePath))
        {
            return false;
        }
        if (string.Equals(registeredImagePath, WindowsService.ImagePath, StringComparison.OrdinalIgnoreCase) ||
            string.Equals(registeredImagePath, WindowsService.LegacyImagePath, StringComparison.OrdinalIgnoreCase))
        {
            return true;
        }
        foreach (var view in new[] { RegistryView.Registry64, RegistryView.Registry32 })
        {
            using var hklm = RegistryKey.OpenBaseKey(RegistryHive.LocalMachine, view);
            using var product = hklm.OpenSubKey(WindowsService.ProductRegistryKey);
            var previousInstall = product?.GetValue("InstallLocation") as string;
            if (string.IsNullOrWhiteSpace(previousInstall) || !Path.IsPathRooted(previousInstall))
            {
                continue;
            }
            var previousFull = Path.GetFullPath(previousInstall);
            if (ServiceData.OverlapsOfficialPath(previousFull))
            {
                continue;
            }
            var previousImage = $"\"{Path.Combine(previousFull, WindowsService.Executable)}\" run";
            if (string.Equals(registeredImagePath, previousImage, StringComparison.OrdinalIgnoreCase))
            {
                return true;
            }
        }
        return false;
    }

    internal static void Uninstall()
    {
        var oldImage = WindowsService.RegisteredImagePath;
        if (oldImage != null)
        {
            if (!string.Equals(oldImage, WindowsService.ImagePath, StringComparison.OrdinalIgnoreCase))
            {
                throw new InvalidOperationException("The existing sing-box-xuzhimo service belongs to another installation.");
            }
            Stop();
            RunSc("delete", WindowsService.Name);
        }
        Registry.LocalMachine.DeleteSubKeyTree(LocalDumpsKey, throwOnMissingSubKey: false);
        Registry.LocalMachine.DeleteSubKeyTree(CrashReport.LocalDumpsKey, throwOnMissingSubKey: false);
        Registry.LocalMachine.DeleteSubKeyTree($@"SYSTEM\CurrentControlSet\Services\EventLog\Application\{WindowsService.Name}", throwOnMissingSubKey: false);
    }

    private static void RegisterCrashDumps()
    {
        using var key = Registry.LocalMachine.CreateSubKey(LocalDumpsKey);
        key.SetValue("DumpFolder", WindowsService.CrashDumpFolder, RegistryValueKind.ExpandString);
        key.SetValue("DumpType", 1, RegistryValueKind.DWord);
        key.SetValue("DumpCount", 10, RegistryValueKind.DWord);
    }

    private static void Configure(bool create, string imagePath)
    {
        RunSc(create ? "create" : "config", WindowsService.Name, "binPath=", imagePath,
            "displayname=", "sing-box for Windows (xuzhimo)", "start=", "auto", "depend=", "Tcpip", "obj=", "LocalSystem");
    }

    private static void RunSc(params string[] arguments)
    {
        var start = new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, "sc.exe"))
        {
            UseShellExecute = false,
            CreateNoWindow = true,
            WorkingDirectory = Environment.SystemDirectory,
        };
        foreach (var argument in arguments)
        {
            start.ArgumentList.Add(argument);
        }
        using var process = Process.Start(start)!;
        process.WaitForExit();
        if (process.ExitCode != 0)
        {
            throw new Win32Exception(process.ExitCode);
        }
    }

    internal static void Start(string[] startup)
    {
        using var service = new ServiceController(WindowsService.Name);
        if (service.Status == ServiceControllerStatus.Running) return;
        if (service.Status != ServiceControllerStatus.StartPending) service.Start(startup);
        var elapsed = Stopwatch.StartNew();
        while (true)
        {
            service.Refresh();
            switch (service.Status)
            {
                case ServiceControllerStatus.Running:
                    return;
                case ServiceControllerStatus.Stopped:
                    QueryServiceStatus(service.ServiceHandle, out var status);
                    throw new Win32Exception(status.Win32ExitCode != 0 ? status.Win32ExitCode : 1064);
            }
            if (elapsed.Elapsed > Timeout) throw new System.ServiceProcess.TimeoutException();
            Thread.Sleep(200);
        }
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct ServiceStatus
    {
        public int ServiceType, CurrentState, ControlsAccepted, Win32ExitCode, ServiceSpecificExitCode, CheckPoint, WaitHint;
    }

    [DllImport("advapi32.dll", ExactSpelling = true)]
    private static extern int QueryServiceStatus(SafeHandle service, out ServiceStatus status);

    internal static bool Stop()
    {
        using var service = new ServiceController(WindowsService.Name);
        if (service.Status == ServiceControllerStatus.Stopped)
        {
            return false;
        }
        if (service.Status != ServiceControllerStatus.StopPending)
        {
            service.Stop(false);
        }
        service.WaitForStatus(ServiceControllerStatus.Stopped, Timeout);
        return true;
    }
}
