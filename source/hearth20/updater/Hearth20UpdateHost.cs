using System;
using System.IO;
using System.Text;
using System.Diagnostics;
using System.Threading;
using System.Security.Cryptography;
using System.Collections.Generic;
using System.Web.Script.Serialization;

internal static class Hearth20UpdateHost {
    static readonly JavaScriptSerializer Json = new JavaScriptSerializer { MaxJsonLength = 16384 };
    static string PlanPath;
    static Dictionary<string,object> Plan;

    static string Text(string key) { return Convert.ToString(Plan[key]); }
    static string Hash(string path) {
        using (var file = File.OpenRead(path))
        using (var sha = SHA256.Create())
            return BitConverter.ToString(sha.ComputeHash(file)).Replace("-", "").ToLowerInvariant();
    }
    static string Quote(string value) { return "\"" + value.Replace("\"", "\\\"") + "\""; }
    static void Write(string path, object value) {
        string temp = path + ".writing";
        File.WriteAllText(temp, Json.Serialize(value), new UTF8Encoding(false));
        if (File.Exists(path)) File.Replace(temp, path, null);
        else File.Move(temp, path);
    }
    static void Record(object result) {
        if (PlanPath == null) return;
        try { Write(PlanPath + ".result", result); }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
    }
    static void Clean(string path) {
        if (String.IsNullOrEmpty(path)) return;
        try { File.Delete(path); }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
    }
    static Process Launch(string target, string arguments) {
        var child = Process.Start(new ProcessStartInfo(target, arguments) {
            UseShellExecute = false, WorkingDirectory = Path.GetDirectoryName(target)
        });
        if (child == null) throw new IOException("Windows did not start Hearth20.");
        return child;
    }
    static void ReplaceWithRetry(string source, string target, string backup) {
        for (int attempt = 0; ; attempt++) {
            try {
                File.Replace(source, target, backup);
                return;
            } catch (Exception error) {
                if (!(error is IOException) && !(error is UnauthorizedAccessException)) throw;
                int code = error.HResult & 0xffff;
                if (attempt == 8 || (code != 5 && code != 32 && code != 33 && code != 1175 && code != 1176)
                    || !File.Exists(source) || !File.Exists(target) || (backup != null && File.Exists(backup)))
                    throw;
            }
            Thread.Sleep(100 * (attempt + 1));
        }
    }
    static void Restore(string target, string backup, string oldHash) {
        if (File.Exists(target) && Hash(target) == oldHash) return;
        if (!File.Exists(backup) || Hash(backup) != oldHash)
            throw new IOException("The previous portable could not be verified.");
        if (File.Exists(target)) {
            string failed = target + ".failed";
            if (File.Exists(failed)) failed += "." + Guid.NewGuid().ToString("N");
            ReplaceWithRetry(backup, target, failed);
        } else {
            File.Move(backup, target);
        }
    }
    static string KeepBackup(string backup, string previous) {
        try {
            if (File.Exists(previous)) File.Replace(backup, previous, null);
            else File.Move(backup, previous);
            return previous;
        } catch (IOException) { return backup; }
        catch (UnauthorizedAccessException) { return backup; }
    }
    static bool StartupConfirmed(Process child, string marker) {
        var deadline = DateTime.UtcNow.AddSeconds(120);
        while (DateTime.UtcNow < deadline) {
            if (File.Exists(marker)) {
                try {
                    var record = Json.Deserialize<Dictionary<string,object>>(File.ReadAllText(marker));
                    if (Convert.ToString(record["version"]) == Text("version")
                        && Convert.ToInt32(record["pid"]) == child.Id && !child.HasExited) return true;
                } catch { /* The app may still be writing the confirmation file. */ }
            }
            if (child.HasExited) return false;
            Thread.Sleep(150);
        }
        return false;
    }

    [STAThread] static int Main(string[] args) {
        if (args.Length != 1) return 2;
        string target = "", backup = "", prepared = "", oldHash = "";
        bool parentExited = false, replaced = false;
        Process child = null;
        try {
            PlanPath = Path.GetFullPath(args[0]);
            if (new FileInfo(PlanPath).Length > 16384) throw new IOException("Invalid update plan.");
            Plan = Json.Deserialize<Dictionary<string,object>>(File.ReadAllText(PlanPath));
            if (Text("edition") != "hearth20-seated") throw new IOException("Wrong application edition.");
            target = Path.GetFullPath(Text("target"));
            string staged = Path.GetFullPath(Text("staged")), expected = Text("sha256");
            if (!target.EndsWith(".exe", StringComparison.OrdinalIgnoreCase)
                || String.Equals(target, staged, StringComparison.OrdinalIgnoreCase)
                || expected.Length != 64 || !File.Exists(target) || !File.Exists(staged))
                throw new IOException("The portable or staged update is missing.");

            using (var parent = Process.GetProcessById(Convert.ToInt32(Plan["pid"]))) {
                if (!String.Equals(Path.GetFullPath(parent.MainModule.FileName), target, StringComparison.OrdinalIgnoreCase))
                    throw new IOException("The running portable did not match the update plan.");
                if (Hash(staged) != expected) throw new IOException("The staged update failed its checksum.");
                using (var file = File.OpenRead(staged))
                    if (file.ReadByte() != 'M' || file.ReadByte() != 'Z')
                        throw new IOException("The update is not a Windows executable.");
                string attempt = Guid.NewGuid().ToString("N");
                prepared = target + ".installing." + attempt;
                backup = target + ".previous." + attempt;
                File.Copy(staged, prepared, false);
                if (Hash(prepared) != expected) throw new IOException("The prepared update failed its checksum.");
                oldHash = Hash(target);
                string marker = PlanPath + ".confirmed";
                if (File.Exists(marker)) File.Delete(marker);
                Write(PlanPath + ".ready", new { ready = true });
                if (!parent.WaitForExit(120000)) throw new IOException("Hearth20 did not close. Try again after closing other copies.");
                parentExited = true;
            }

            ReplaceWithRetry(prepared, target, backup);
            replaced = true;
            child = Launch(target, "-- --hearth20-update-confirm " + Quote(PlanPath));
            if (!StartupConfirmed(child, PlanPath + ".confirmed"))
                throw new IOException("The new version did not finish starting.");
            backup = KeepBackup(backup, target + ".previous");
            Clean(staged);
            Record(new { ok = true, version = Text("version"), previous_sha256 = oldHash, backup = backup });
            return 0;
        } catch (Exception error) {
            if (parentExited) {
                try {
                    if (child != null && !child.HasExited) {
                        child.Kill();
                        if (!child.WaitForExit(10000)) throw new IOException("The new portable is still running.");
                    }
                    Restore(target, backup, oldHash);
                    string message = replaced
                        ? "The new version could not start. Your previous portable was restored."
                        : "Windows could not replace the portable. Your previous version was kept.";
                    Record(new { ok = false, rolled_back = replaced, message = message, detail = error.Message });
                    Launch(target, "").Dispose();
                } catch (Exception recovery) {
                    Record(new { ok = false, message = "The update could not reopen Hearth20. Open the portable from its folder.",
                        detail = error.Message, recovery_detail = recovery.Message, backup = backup });
                }
            } else {
                Record(new { ok = false, message = error.Message });
            }
            return 1;
        } finally {
            if (child != null) child.Dispose();
            Clean(prepared);
        }
    }
}
