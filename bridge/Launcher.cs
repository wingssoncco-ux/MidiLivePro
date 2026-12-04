using System;
using System.IO;
using System.Diagnostics;
using System.Windows.Forms;
class Launcher {
 [STAThread] static void Main(){
 try {
 string dir=Path.Combine(Path.GetTempPath(),"MidiLiveProBridge-"+Guid.NewGuid().ToString("N"));
 Directory.CreateDirectory(dir);
 foreach(string name in new[]{"UniversalBridge.ps1","MidiLiveProBridge.ps1","export_names.lua"}){
 using(var input=typeof(Launcher).Assembly.GetManifestResourceStream(name))
 using(var output=File.Create(Path.Combine(dir,name))) input.CopyTo(output);
 }
 string lua=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments),"MidiLivePro-export_names.lua");
 if(!File.Exists(lua)) File.Copy(Path.Combine(dir,"export_names.lua"),lua);
 var p=new ProcessStartInfo("powershell.exe","-NoProfile -STA -ExecutionPolicy RemoteSigned -File \""+Path.Combine(dir,"UniversalBridge.ps1")+"\"");
 p.UseShellExecute=false;p.CreateNoWindow=true;
 using(var process=Process.Start(p))process.WaitForExit();
 }catch(Exception e){MessageBox.Show(e.Message,"MIDI LIVE PRO Bridge");}
 }
}