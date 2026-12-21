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
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {{
    override fun onCreate(savedInstanceState: Bundle?) {{
        super.onCreate(savedInstanceState)
        window.setFlags(
            WindowManager.LayoutParams.FLAG_SECURE,
            WindowManager.LayoutParams.FLAG_SECURE
        )
    }}

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {{
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "id.ihsan.berkasku/secure")
            .setMethodCallHandler {{ call, result ->
                if (call.method == "setSecure") {{
                    val on = call.argument<Boolean>("on") ?: true
                    runOnUiThread {{
                        if (on) {{
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }} else {{
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }}
                    }}
                    result.success(null)
                }} else {{
                    result.notImplemented()
                }}
            }}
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
    for extra in ("ic_stat_notify.png", "ic_launcher_bg.png"):
        src = os.path.join(ICON_SRC, "drawable-nodpi", extra)
        if os.path.exists(src):
            os.makedirs(os.path.join(RES, "drawable-nodpi"), exist_ok=True)
            shutil.copy(src, os.path.join(RES, "drawable-nodpi", extra))
    fg = os.path.join(ICON_SRC, "drawable-nodpi", "ic_launcher_foreground.png")
    if os.path.exists(fg):
        os.makedirs(os.path.join(RES, "drawable-nodpi"), exist_ok=True)
        shutil.copy(fg, os.path.join(RES, "drawable-nodpi", "ic_launcher_foreground.png"))
        os.makedirs(os.path.join(RES, "mipmap-anydpi-v26"), exist_ok=True)
        with open(os.path.join(RES, "mipmap-anydpi-v26", "ic_launcher.xml"), "w", encoding="utf-8") as f:
            f.write(
                '<?xml version="1.0" encoding="utf-8"?>\n'
                '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
                '    <background android:drawable="@drawable/ic_launcher_bg"/>\n'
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
    # Cegah penyusutan resource (R8) membuang ikon notifikasi yang dipanggil lewat nama.
    os.makedirs(os.path.join(RES, "raw"), exist_ok=True)
    with open(os.path.join(RES, "raw", "keep.xml"), "w", encoding="utf-8") as f:
        f.write(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            '<resources xmlns:tools="http://schemas.android.com/tools"\n'
            '    tools:keep="@drawable/ic_stat_notify,@drawable/ic_launcher_foreground,@drawable/ic_launcher_bg,@mipmap/ic_launcher" />\n'
        )
    print("Ikon aplikasi dipasang.")


# --- Notifikasi terjadwal (pengingat masa berlaku) ---
with open(MANIFEST, encoding="utf-8") as f:
    m = f.read()
notif_perms = (
    '    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>\n'
    '    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>\n'
)
if "POST_NOTIFICATIONS" not in m:
    m = m.replace("<application", notif_perms + "    <application", 1)
receivers = (
    '        <receiver android:exported="false"\n'
    '            android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"/>\n'
    '        <receiver android:exported="false"\n'
    '            android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">\n'
    '            <intent-filter>\n'
    '                <action android:name="android.intent.action.BOOT_COMPLETED"/>\n'
    '                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>\n'
    '                <action android:name="android.intent.action.QUICKBOOT_POWERON"/>\n'
    '                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>\n'
    '            </intent-filter>\n'
    '        </receiver>\n'
)
if "ScheduledNotificationReceiver" not in m:
    m = m.replace("</application>", receivers + "    </application>", 1)
with open(MANIFEST, "w", encoding="utf-8") as f:
    f.write(m)

# flutter_local_notifications butuh core library desugaring
DESUGAR_VER = "2.1.4"
kts = "android/app/build.gradle.kts"
groovy = "android/app/build.gradle"
if os.path.exists(kts):
    with open(kts, encoding="utf-8") as f:
        g = f.read()
    if "isCoreLibraryDesugaringEnabled" not in g:
        if not re.search(r"compileOptions\s*\{", g):
            sys.exit("compileOptions tidak ditemukan di build.gradle.kts")
        g = re.sub(r"(compileOptions\s*\{)", r"\1\n        isCoreLibraryDesugaringEnabled = true", g, count=1)
    if "coreLibraryDesugaring(" not in g:
        dep = f'    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:{DESUGAR_VER}")\n'
        if re.search(r"^dependencies\s*\{", g, re.M):
            g = re.sub(r"(^dependencies\s*\{\n)", r"\1" + dep, g, count=1, flags=re.M)
        else:
            g = g.rstrip("\n") + "\n\ndependencies {\n" + dep + "}\n"
    # Aturan R8: kelas bahasa Mandarin/Jepang/Korea/Devanagari milik ML Kit tidak dipakai (hanya Latin).
    with open("android/app/proguard-rules.pro", "w", encoding="utf-8") as f:
        f.write("-dontwarn com.google.mlkit.vision.text.**\n")
    if "proguard-rules.pro" not in g:
        if not re.search(r"release\s*\{", g):
            sys.exit("blok release tidak ditemukan di build.gradle.kts")
        g = re.sub(
            r"(release\s*\{)",
            r'\1\n            proguardFiles(getDefaultProguardFile("proguard-android.txt"), "proguard-rules.pro")',
            g,
            count=1,
        )
    with open(kts, "w", encoding="utf-8") as f:
        f.write(g)
    print("Desugaring (kts) aktif.")
elif os.path.exists(groovy):
    with open(groovy, encoding="utf-8") as f:
        g = f.read()
    if "coreLibraryDesugaringEnabled" not in g:
        g = re.sub(r"(compileOptions\s*\{)", r"\1\n        coreLibraryDesugaringEnabled true", g, count=1)
    if "coreLibraryDesugaring '" not in g:
        dep = f"    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:{DESUGAR_VER}'\n"
        if re.search(r"^dependencies\s*\{", g, re.M):
            g = re.sub(r"(^dependencies\s*\{\n)", r"\1" + dep, g, count=1, flags=re.M)
        else:
            g = g.rstrip("\n") + "\n\ndependencies {\n" + dep + "}\n"
    with open("android/app/proguard-rules.pro", "w", encoding="utf-8") as f:
        f.write("-dontwarn com.google.mlkit.vision.text.**\n")
    if "proguard-rules.pro" not in g:
        g = re.sub(
            r"(release\s*\{)",
            r"\1\n            proguardFiles getDefaultProguardFile('proguard-android.txt'), 'proguard-rules.pro'",
            g,
            count=1,
        )
    with open(groovy, "w", encoding="utf-8") as f:
        f.write(g)
    print("Desugaring (groovy) aktif.")
else:
    sys.exit("build.gradle(.kts) aplikasi tidak ditemukan.")
