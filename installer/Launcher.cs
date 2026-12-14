using System;
using System.Diagnostics;
using System.IO;
using System.Windows.Forms;
using System.Runtime.InteropServices;

internal static class Program {
    [DllImport("shell32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern int SetCurrentProcessExplicitAppUserModelID(string appId);
    [STAThread]
    private static void Main() {
        try {
            // Match the AppUserModelID of the installed PowerShell engine and Start menu shortcut.
            SetCurrentProcessExplicitAppUserModelID("CWTech.CWWinOptimizer");
            string root = AppDomain.CurrentDomain.BaseDirectory;
            string engine = Path.Combine(root, "engine", "CW-WinOptimizer-2.4.ps1");
            string powershell = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe");
            if (!File.Exists(engine) || !File.Exists(powershell))
                throw new FileNotFoundException("CW-WinOptimizer engine or Windows PowerShell 5.1 not found. Reinstall CW-WinOptimizer.");
            // Local, fixed engine path only. No network download or arbitrary arguments.
            var start = new ProcessStartInfo(powershell,
                "-NoLogo -NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File \"" + engine + "\"");
            start.UseShellExecute = false;
            start.CreateNoWindow = true;
            start.WorkingDirectory = root;
            foreach (string key in new [] { "CW_RUNNING_COMMIT", "CW_PENDING_UPDATE_COMMIT", "CW_UPDATE_READY_FILE", "CW_UPDATE_READY_EVENT" })
                start.EnvironmentVariables.Remove(key);
            using (var child = Process.Start(start)) {
                if (child == null) throw new InvalidOperationException("Unable to start CW-WinOptimizer.");
            }
        } catch (Exception ex) {
            MessageBox.Show(ex.Message, "CW-WinOptimizer", MessageBoxButtons.OK, MessageBoxIcon.Error);
        }
    }
}
