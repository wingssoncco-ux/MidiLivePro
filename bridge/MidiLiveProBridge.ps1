param([int]$Port = -1, [switch]$Watch, [int]$InputPort = -1, [switch]$NoAck)
$ErrorActionPreference = 'Stop'
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Threading;
public static class MlpMidi {
 [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
 public struct Caps { public ushort mid,pid; public uint version; [MarshalAs(UnmanagedType.ByValTStr,SizeConst=32)] public string name; public ushort tech,voices,notes,mask; public uint support; }
 [StructLayout(LayoutKind.Sequential)]
 struct Header { public IntPtr data; public uint length,recorded; public UIntPtr user; public uint flags; public IntPtr next; public UIntPtr reserved; public uint offset; [MarshalAs(UnmanagedType.ByValArray,SizeConst=8)] public UIntPtr[] extra; }
 [DllImport("winmm.dll")] public static extern uint midiOutGetNumDevs();
 [DllImport("winmm.dll",CharSet=CharSet.Unicode)] public static extern uint midiOutGetDevCapsW(UIntPtr id,out Caps caps,uint size);
 [DllImport("winmm.dll")] public static extern uint midiOutOpen(out IntPtr h,uint id,IntPtr cb,IntPtr instance,uint flags);
 [DllImport("winmm.dll")] public static extern uint midiOutClose(IntPtr h);
 [DllImport("winmm.dll")] static extern uint midiOutPrepareHeader(IntPtr h,IntPtr p,uint size);
 [DllImport("winmm.dll")] static extern uint midiOutLongMsg(IntPtr h,IntPtr p,uint size);
 [DllImport("winmm.dll")] static extern uint midiOutUnprepareHeader(IntPtr h,IntPtr p,uint size);
 [DllImport("winmm.dll")] static extern uint midiOutReset(IntPtr h);
 [StructLayout(LayoutKind.Sequential,CharSet=CharSet.Unicode)]
 public struct InCaps { public ushort mid,pid; public uint version; [MarshalAs(UnmanagedType.ByValTStr,SizeConst=32)] public string name; public uint support; }
 [DllImport("winmm.dll")] public static extern uint midiInGetNumDevs();
 [DllImport("winmm.dll",CharSet=CharSet.Unicode)] static extern uint midiInGetDevCapsW(UIntPtr id,out InCaps caps,uint size);
 [DllImport("winmm.dll")] static extern uint midiInOpen(out IntPtr h,uint id,IntPtr cb,IntPtr instance,uint flags);
 [DllImport("winmm.dll")] static extern uint midiInPrepareHeader(IntPtr h,IntPtr p,uint size);
 [DllImport("winmm.dll")] static extern uint midiInAddBuffer(IntPtr h,IntPtr p,uint size);
 [DllImport("winmm.dll")] static extern uint midiInStart(IntPtr h);
 [DllImport("winmm.dll")] static extern uint midiInReset(IntPtr h);
 [DllImport("winmm.dll")] static extern uint midiInUnprepareHeader(IntPtr h,IntPtr p,uint size);
 [DllImport("winmm.dll")] static extern uint midiInClose(IntPtr h);
 public static string InputName(uint i){InCaps c;Check(midiInGetDevCapsW((UIntPtr)i,out c,(uint)Marshal.SizeOf(typeof(InCaps))));return c.name;}
 public sealed class AckReader:IDisposable {
  IntPtr h,p,b; bool prepared; uint size=(uint)Marshal.SizeOf(typeof(Header));
  public AckReader(uint id){try{Check(midiInOpen(out h,id,IntPtr.Zero,IntPtr.Zero,0));p=Marshal.AllocHGlobal((int)size);b=Marshal.AllocHGlobal(4096);Header v=new Header();v.data=b;v.length=4096;v.extra=new UIntPtr[8];Marshal.StructureToPtr(v,p,false);Check(midiInPrepareHeader(h,p,size));prepared=true;Check(midiInAddBuffer(h,p,size));Check(midiInStart(h));}catch{Dispose();throw;}}
  public int Wait(int ms){var clock=System.Diagnostics.Stopwatch.StartNew();var bytes=new System.Collections.Generic.List<byte>();while(clock.ElapsedMilliseconds<ms){Header v=Marshal.PtrToStructure<Header>(p);if((v.flags&1)!=0){byte[] a=new byte[Math.Min(v.recorded,4096u)];Marshal.Copy(b,a,0,a.Length);foreach(byte x in a){if(x>=248)continue;if(x==240)bytes.Clear();bytes.Add(x);if(x==247){if(bytes.Count==8&&bytes[0]==240&&bytes[1]==125&&bytes[2]==77&&bytes[3]==76&&bytes[4]==4&&bytes[5]<128&&bytes[6]<128)return (bytes[5]<<7)|bytes[6];bytes.Clear();}if(bytes.Count>1024)bytes.Clear();}Check(midiInAddBuffer(h,p,size));}Thread.Sleep(10);}return -1;}
  public void Dispose(){if(h!=IntPtr.Zero){midiInReset(h);if(prepared&&midiInUnprepareHeader(h,p,size)!=0)return;midiInClose(h);h=IntPtr.Zero;}if(p!=IntPtr.Zero){Marshal.FreeHGlobal(p);p=IntPtr.Zero;}if(b!=IntPtr.Zero){Marshal.FreeHGlobal(b);b=IntPtr.Zero;}}
 }
 static void Check(uint n){if(n!=0)throw new Exception("WinMM error "+n);}
 public static string Name(uint i){Caps c;Check(midiOutGetDevCapsW((UIntPtr)i,out c,(uint)Marshal.SizeOf(typeof(Caps))));return c.name;}
 public static void Send(IntPtr h,byte[] data){
  uint size=(uint)Marshal.SizeOf(typeof(Header));IntPtr p=Marshal.AllocHGlobal((int)size), b=Marshal.AllocHGlobal(data.Length);bool prepared=false;
  try{Marshal.Copy(data,0,b,data.Length);Header v=new Header();v.data=b;v.length=(uint)data.Length;v.extra=new UIntPtr[8];Marshal.StructureToPtr(v,p,false);Check(midiOutPrepareHeader(h,p,size));prepared=true;Check(midiOutLongMsg(h,p,size));for(int i=0;i<500;i++){if((Marshal.PtrToStructure<Header>(p).flags&1)!=0)return;Thread.Sleep(10);}throw new Exception("MIDI timeout");}
  finally{if(prepared){uint result=midiOutUnprepareHeader(h,p,size);if(result!=0){midiOutReset(h);result=midiOutUnprepareHeader(h,p,size);}if(result!=0)throw new Exception("MIDI buffer still owned by driver: "+result);}Marshal.FreeHGlobal(b);Marshal.FreeHGlobal(p);}
 }
}
'@
$count=[MlpMidi]::midiOutGetNumDevs()
for($i=0;$i -lt $count;$i++){Write-Host "$i : $([MlpMidi]::Name($i))"}
if($Port -lt 0){$Port=[int](Read-Host 'Select Android USB MIDI OUTPUT port')}
if($Port -lt 0 -or $Port -ge $count){throw 'Invalid MIDI port'}
if(!$NoAck){
 $inputs=[MlpMidi]::midiInGetNumDevs()
 for($i=0;$i -lt $inputs;$i++){Write-Host "INPUT $i : $([MlpMidi]::InputName($i))"}
 if($InputPort -lt 0){$InputPort=[int](Read-Host 'Select Android USB MIDI INPUT for confirmation')}
 if($InputPort -lt 0 -or $InputPort -ge $inputs){throw 'Invalid MIDI input'}
}
$path=Join-Path $env:TEMP 'MidiLivePro-names.tsv'
$last=''
do {
 if(Test-Path $path){
  $hash=(Get-FileHash $path).Hash
  if($hash -ne $last){
   $lines=[IO.File]::ReadAllLines($path,[Text.Encoding]::UTF8)
   if($lines.Length -ne 128){throw 'Incomplete export'}
   $seen=@{}
   foreach($line in $lines){$parts=$line.Split([char]9,2);$n=0;if($parts.Length -ne 2 -or ![int]::TryParse($parts[0],[ref]$n) -or $n -lt 0 -or $n -gt 127 -or $seen.ContainsKey($n) -or [Text.Encoding]::UTF8.GetByteCount($parts[1]) -gt 509){throw 'Invalid, duplicate or oversized program label'};$seen[$n]=$true}
   $h=[IntPtr]::Zero
   $rc=[MlpMidi]::midiOutOpen([ref]$h,[uint32]$Port,[IntPtr]::Zero,[IntPtr]::Zero,0)
   if($rc -ne 0){throw "Cannot open MIDI output: $rc"}
   $ack=$null
   try {
    if(!$NoAck){$ack=New-Object 'MlpMidi+AckReader' -ArgumentList ([uint32]$InputPort)}
    [MlpMidi]::Send($h,[byte[]]@(240,125,77,76,2,247))
    foreach($line in $lines){
     $parts=$line.Split([char]9,2);$n=[int]$parts[0]
     if($n -lt 0 -or $n -gt 127){throw 'Invalid program'}
     $msg=[Collections.Generic.List[byte]]::new()
     $msg.AddRange([byte[]]@(240,125,77,76,1,$n))
     foreach($b in [Text.Encoding]::UTF8.GetBytes($parts[1])){$msg.Add([byte]($b -shr 4));$msg.Add([byte]($b -band 15))}
     $msg.Add(247);[MlpMidi]::Send($h,$msg.ToArray())
    }
    [MlpMidi]::Send($h,[byte[]]@(240,125,77,76,3,247))
    if($NoAck){Write-Warning '128 labels sent; reception NOT verified'}
    else{$received=$ack.Wait(5000);if($received -ne 128){throw "Sync not confirmed (Android count: $received; -1 means timeout)"};Write-Host 'SYNC CONFIRMED: 128/128' -ForegroundColor Green}
    $last=$hash
   } finally {if($null -ne $ack){$ack.Dispose()};[void][MlpMidi]::midiOutClose($h)}
  }
 } elseif(!$Watch){throw 'Run export_names.lua in Kontakt first'}
 if($Watch){Start-Sleep -Milliseconds 1000}
} while($Watch)
