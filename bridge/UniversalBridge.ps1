# Windows PowerShell 5.1+, no audio driver required.
param([int]$Port=-1)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
$form=New-Object Windows.Forms.Form
$form.Text='MIDI LIVE PRO Universal Bridge'
$form.Size=New-Object Drawing.Size(620,680)
$form.StartPosition='CenterScreen'
$bar=New-Object Windows.Forms.FlowLayoutPanel
$bar.Dock='Top';$bar.Height=80
$grid=New-Object Windows.Forms.DataGridView
$grid.Dock='Fill';$grid.AllowUserToAddRows=$false;$grid.AllowUserToDeleteRows=$false
$grid.AutoSizeColumnsMode='Fill'
[void]$grid.Columns.Add('Program','MIDI program (0-127)')
[void]$grid.Columns.Add('Name','Instrument name')
$grid.Columns[0].ReadOnly=$true
for($i=0;$i -lt 128;$i++){[void]$grid.Rows.Add($i,'')}
$path=Join-Path $env:TEMP 'MidiLivePro-names.tsv'
function Load-Tsv($file){
 $map=@{}
 foreach($line in [IO.File]::ReadAllLines($file,[Text.Encoding]::UTF8)){
  $p=$line.Split([char]9,2);$n=0
  if($p.Length -ne 2 -or ![int]::TryParse($p[0],[ref]$n) -or $n -lt 0 -or $n -gt 127 -or $map.ContainsKey($n)){throw 'Invalid or duplicate program in TSV'}
  $map[$n]=$p[1]
 }
 if($map.Count -ne 128){throw 'TSV must contain all 128 program numbers'}
 for($i=0;$i -lt 128;$i++){$grid.Rows[$i].Cells[1].Value=$map[$i]}
}
function Add-Button($name,$action){
 $b=New-Object Windows.Forms.Button;$b.Text=$name;$b.AutoSize=$true
 $b.Add_Click($action);$bar.Controls.Add($b)
}
Add-Button 'Load Kontakt Lua export' {try{Load-Tsv $path}catch{[Windows.Forms.MessageBox]::Show($_.Exception.Message)}}
Add-Button 'Import TSV' {try{$d=New-Object Windows.Forms.OpenFileDialog;$d.Filter='TSV|*.tsv';if($d.ShowDialog() -eq 'OK'){Load-Tsv $d.FileName}}catch{[Windows.Forms.MessageBox]::Show($_.Exception.Message)}}
Add-Button 'Paste ordered names' {try{$lines=[Windows.Forms.Clipboard]::GetText() -split '\r?\n';if($lines.Count -gt 128){throw 'Maximum 128 lines'};for($i=0;$i -lt 128;$i++){$grid.Rows[$i].Cells[1].Value=if($i -lt $lines.Count){$lines[$i]}else{''}}}catch{[Windows.Forms.MessageBox]::Show($_.Exception.Message)}}
Add-Button 'Save and send USB MIDI' {try{
 $grid.EndEdit()
 $lines=for($i=0;$i -lt 128;$i++){"$i"+[char]9+([string]$grid.Rows[$i].Cells[1].Value -replace '[\r\n\t]',' ')}
 [IO.File]::WriteAllLines($path,[string[]]$lines,(New-Object Text.UTF8Encoding($false)))
 $sender=Join-Path $PSScriptRoot 'MidiLiveProBridge.ps1'
 Start-Process powershell.exe -ArgumentList ('-NoExit -NoProfile -File "'+$sender+'" -Port '+$Port)
}catch{[Windows.Forms.MessageBox]::Show($_.Exception.Message)}}
$form.Controls.Add($grid);$form.Controls.Add($bar)
[void]$form.ShowDialog()
