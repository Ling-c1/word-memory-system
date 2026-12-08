# -*- coding: utf-8 -*-
"""创建桌面快捷方式：直接打开单词记忆系统管理后台"""
import os
import sys
import win32com.client

CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
ICON = r"C:\Users\27836\AppData\Local\WordMemory\admin.ico"
URL = "http://47.97.245.193/"

desktop = os.path.join(os.environ["USERPROFILE"], "Desktop")
lnk_path = os.path.join(desktop, "单词记忆管理后台.lnk")

ws = win32com.client.Dispatch("WScript.Shell")
sc = ws.CreateShortcut(lnk_path)
sc.TargetPath = CHROME
sc.Arguments = "--app=" + URL
sc.IconLocation = ICON + ",0"
sc.Description = "单词记忆系统 - 管理后台 (47.97.245.193)"
sc.WorkingDirectory = os.path.dirname(CHROME)
sc.Save()

print("STATUS:", "OK" if os.path.exists(lnk_path) else "FAIL")
print("PATH:", lnk_path)
if os.path.exists(lnk_path):
    print("SIZE:", os.path.getsize(lnk_path))
