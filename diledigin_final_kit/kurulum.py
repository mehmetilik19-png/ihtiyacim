from pathlib import Path
import datetime, re, shutil, plistlib, xml.etree.ElementTree as ET
root=Path.cwd(); kit=Path(__file__).resolve().parent
name='Dilediğin'; backup=root/('.diledigin_backup_'+datetime.datetime.now().strftime('%Y%m%d_%H%M%S_%f'))
manifest=root/'android/app/src/main/AndroidManifest.xml'; plist=root/'ios/Runner/Info.plist'
if not (root/'pubspec.yaml').is_file() or not manifest.is_file() or not plist.is_file():
    raise SystemExit('Flutter proje ana klasorunde (pubspec.yaml, android ve ios klasorleri) calistirin.')
changes={}
xml=manifest.read_text(encoding='utf-8')
def set_attrs(m):
    tag=m.group(0)
    attrs={'android:label':name,'android:icon':'@mipmap/diledigin_launcher','android:roundIcon':'@mipmap/diledigin_launcher'}
    for attr,value in attrs.items():
        pattern=r'(?<![\w:])'+re.escape(attr)+r'\s*=\s*([\"\'])(.*?)\1'
        if re.search(pattern,tag,re.S): tag=re.sub(pattern,lambda _:f'{attr}="{value}"',tag,count=1,flags=re.S)
        else: tag=tag[:-1]+f' {attr}="{value}">'
    return tag
xml,n=re.subn(r'<application\b[^>]*>',set_attrs,xml,count=1,flags=re.S)
if n!=1: raise SystemExit('Android application etiketi bulunamadi.')
ET.fromstring(xml)
changes[manifest]=xml.encode('utf-8')
data=plistlib.loads(plist.read_bytes()); data['CFBundleDisplayName']=name; data['CFBundleName']=name
changes[plist]=plistlib.dumps(data,sort_keys=False)
for p in (kit/'native/android').rglob('*.png'):
    changes[root/'android/app/src/main/res'/p.relative_to(kit/'native/android')]=p.read_bytes()
# Use existing standard asset catalog. Do not modify signing or build settings.
appicons=root/'ios/Runner/Assets.xcassets/AppIcon.appiconset'
if not appicons.is_dir(): raise SystemExit('Standart iOS AppIcon.appiconset bulunamadi. Ozel ikon ayari kontrol edilmeli.')
for p in (kit/'native/ios').iterdir(): changes[appicons/p.name]=p.read_bytes()
changes[root/'assets/diledigin/logo.png']=(kit/'logo.png').read_bytes()
# Replace only exact visible title/label literals, not database keys or identifiers.
for p in (root/'lib').rglob('*.dart'):
    old=p.read_text(encoding='utf-8')
    new=re.sub(r'(?<!\w)(title|label)\s*:\s*([\"\'])(?:İHTİYACIM|İhtiyacım|ihtiyacım|IHTIYACIM|Ihtiyacim|ihtiyacim)\2',lambda m:m[1]+': '+m[2]+name+m[2],old)
    if new!=old: changes[p]=new.encode('utf-8')
# Backup first; do not delete old files. Record new files for rollback.
backup.mkdir(); created=[]
for p in changes:
    if p.exists():
        dest=backup/p.relative_to(root);dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(p,dest)
    else: created.append(str(p.relative_to(root)))
(backup/'new_files.txt').write_text('\n'.join(created),encoding='utf-8')
for p,content in changes.items():
    p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(content)
# Report references only: old technical identifiers and Firebase keys must not be blindly replaced.
pattern=re.compile(r'ihtiyac[ıi]m|İHTİYACIM|İHTİYACIM',re.I)
lines=[]
for folder in ('lib','android/app/src','ios/Runner','web'):
    for p in (root/folder).rglob('*'):
        if not p.is_file() or p.suffix.lower() not in ('.dart','.xml','.plist','.strings','.html','.json','.kt','.swift'): continue
        try: text=p.read_text(encoding='utf-8')
        except (UnicodeError,OSError): continue
        for i,line in enumerate(text.splitlines(),1):
            if pattern.search(line): lines.append(f'{p.relative_to(root)}:{i}')
(root/'diledigin_kontrol.txt').write_text('Eski marka referansi olabilecek satirlar (teknik kimlikleri degistirmeyin):\n'+'\n'.join(lines),encoding='utf-8')
print('Diledigin: ad ve ikonlar guncellendi. Yedek:',backup.name)
print('Paket kimlikleri, Firebase ve imzalama ayarlari degistirilmedi.')
print('diledigin_kontrol.txt dosyasini ve eski gorselleri kontrol edin.')
print('Surum kodunu Play Console ve App Store Connect deki son yuklemelerden yuksek yapin.')
