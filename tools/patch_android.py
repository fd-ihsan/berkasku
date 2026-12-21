#!/usr/bin/env python3
"""Menyesuaikan folder android/ hasil `flutter create` untuk Berkasku.

- UCropActivity (editor crop/rotasi dari image_cropper)
- Izin: INTERNET (sinkron Drive nanti) dan USE_BIOMETRIC (sidik jari)
- Nama aplikasi: Berkasku
- allowBackup=false (agar PIN di penyimpanan aman tidak rusak saat restore)
- MainActivity memakai FlutterFragmentActivity (wajib untuk local_auth)
  dan FLAG_SECURE (layar tidak bisa di-screenshot / tampil di recent apps)
"""
import glob
import os
import re
import sys

MANIFEST = "android/app/src/main/AndroidManifest.xml"

if not os.path.exists(MANIFEST):
    sys.exit("AndroidManifest.xml tidak ditemukan. Jalankan flutter create dulu.")

with open(MANIFEST, encoding="utf-8") as f:
    s = f.read()

perms = (
    '    <uses-permission android:name="android.permission.INTERNET"/>\n'
    '    <uses-permission android:name="android.permission.USE_BIOMETRIC"/>\n'
)
if "USE_BIOMETRIC" not in s:
    s = s.replace("<application", perms + "    <application", 1)

s = re.sub(r'android:label="[^"]*"', 'android:label="Berkasku"', s, count=1)

if "android:allowBackup" not in s:
    s = s.replace("<application", '<application\n        android:allowBackup="false"', 1)

ucrop = (
    '        <activity\n'
    '            android:name="com.yalantis.ucrop.UCropActivity"\n'
    '            android:screenOrientation="portrait"\n'
    '            android:theme="@style/Theme.AppCompat.Light.NoActionBar"/>\n'
)
if "UCropActivity" not in s:
    s = s.replace("</application>", ucrop + "    </application>", 1)

with open(MANIFEST, "w", encoding="utf-8") as f:
    f.write(s)

# --- MainActivity ---
found = glob.glob("android/app/src/main/**/MainActivity.*", recursive=True)
if not found:
    sys.exit("MainActivity tidak ditemukan.")

old = found[0]
with open(old, encoding="utf-8") as f:
    src = f.read()
m = re.search(r"^\s*package\s+([\w.]+)", src, re.M)
if not m:
    sys.exit("Nama package MainActivity tidak ditemukan.")
package = m.group(1)

for path in found:
    os.remove(path)

target = os.path.join(os.path.dirname(old), "MainActivity.kt")
with open(target, "w", encoding="utf-8") as f:
    f.write(
        f"""package {package}

import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity

class MainActivity : FlutterFragmentActivity() {{
    override fun onCreate(savedInstanceState: Bundle?) {{
        super.onCreate(savedInstanceState)
        window.setFlags(
            WindowManager.LayoutParams.FLAG_SECURE,
            WindowManager.LayoutParams.FLAG_SECURE
        )
    }}
}}
"""
    )

print("Patch Android selesai. package =", package)

# --- Ikon aplikasi ---
import shutil

RES = "android/app/src/main/res"
ICON_SRC = os.path.join(os.path.dirname(os.path.abspath(__file__)), "icon")
if os.path.isdir(ICON_SRC):
    for dens in ("mdpi", "hdpi", "xhdpi", "xxhdpi", "xxxhdpi"):
        src = os.path.join(ICON_SRC, f"mipmap-{dens}", "ic_launcher.png")
        dst_dir = os.path.join(RES, f"mipmap-{dens}")
        if os.path.exists(src):
            os.makedirs(dst_dir, exist_ok=True)
            shutil.copy(src, os.path.join(dst_dir, "ic_launcher.png"))
    fg = os.path.join(ICON_SRC, "drawable-nodpi", "ic_launcher_foreground.png")
    if os.path.exists(fg):
        os.makedirs(os.path.join(RES, "drawable-nodpi"), exist_ok=True)
        shutil.copy(fg, os.path.join(RES, "drawable-nodpi", "ic_launcher_foreground.png"))
        os.makedirs(os.path.join(RES, "mipmap-anydpi-v26"), exist_ok=True)
        with open(os.path.join(RES, "mipmap-anydpi-v26", "ic_launcher.xml"), "w", encoding="utf-8") as f:
            f.write(
                '<?xml version="1.0" encoding="utf-8"?>\n'
                '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
                '    <background android:drawable="@color/ic_launcher_background"/>\n'
                '    <foreground android:drawable="@drawable/ic_launcher_foreground"/>\n'
                '</adaptive-icon>\n'
            )
        os.makedirs(os.path.join(RES, "values"), exist_ok=True)
        with open(os.path.join(RES, "values", "ic_launcher_background.xml"), "w", encoding="utf-8") as f:
            f.write(
                '<?xml version="1.0" encoding="utf-8"?>\n'
                '<resources>\n'
                '    <color name="ic_launcher_background">#2F6FED</color>\n'
                '</resources>\n'
            )
    print("Ikon aplikasi dipasang.")
