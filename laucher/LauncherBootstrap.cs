using System;
using System.Diagnostics;
using System.IO;
using System.Windows.Forms;

internal static class LauncherBootstrap
{
    [STAThread]
    private static int Main(string[] args)
    {
        bool test = args.Length == 1 && args[0] == "-SmokeTest";
        try
        {
            string folder = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "laucher");
            string script = Path.Combine(folder, "launcher.ps1");
            if (!File.Exists(script))
                throw new FileNotFoundException("Falta el archivo " + script);

            var start = new ProcessStartInfo
            {
                FileName = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe"),
                WorkingDirectory = folder,
                Arguments = "-NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File \"" +
                            script + "\"" + (test ? " -SmokeTest" : ""),
                UseShellExecute = false,
                CreateNoWindow = true,
                RedirectStandardError = true
            };
            using (var child = Process.Start(start))
            {
                string error = child.StandardError.ReadToEnd();
                child.WaitForExit();
                if (child.ExitCode != 0)
                    throw new InvalidOperationException(String.IsNullOrWhiteSpace(error)
                        ? "No se pudo iniciar LARPEX." : error);
            }
            return 0;
        }
        catch (Exception ex)
        {
            if (test) Console.Error.WriteLine(ex.Message);
            else MessageBox.Show(ex.Message, "LARPEX by ShadowNight", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }
}
