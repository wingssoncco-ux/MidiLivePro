param([int]$Port = -1, [switch]$Watch)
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
$path=Join-Path $env:TEMP 'MidiLivePro-names.tsv'
$last=''
do {
 if(Test-Path $path){
  $hash=(Get-FileHash $path).Hash
  if($hash -ne $last){
   $lines=[IO.File]::ReadAllLines($path,[Text.Encoding]::UTF8)
   if($lines.Length -ne 128){throw 'Incomplete export'}
   $h=[IntPtr]::Zero
   $rc=[MlpMidi]::midiOutOpen([ref]$h,[uint32]$Port,[IntPtr]::Zero,[IntPtr]::Zero,0)
   if($rc -ne 0){throw "Cannot open MIDI output: $rc"}
   try {
    foreach($line in $lines){
     $parts=$line.Split([char]9,2);$n=[int]$parts[0]
     if($n -lt 0 -or $n -gt 127){throw 'Invalid program'}
     $msg=[Collections.Generic.List[byte]]::new()
     $msg.AddRange([byte[]]@(240,125,77,76,1,$n))
     foreach($b in [Text.Encoding]::UTF8.GetBytes($parts[1])){$msg.Add([byte]($b -shr 4));$msg.Add([byte]($b -band 15))}
     $msg.Add(247);[MlpMidi]::Send($h,$msg.ToArray())
    }
    $last=$hash;Write-Host '128 program labels sent'
   } finally {[void][MlpMidi]::midiOutClose($h)}
  }
 } elseif(!$Watch){throw 'Run export_names.lua in Kontakt first'}
 if($Watch){Start-Sleep -Milliseconds 1000}
} while($Watch)
