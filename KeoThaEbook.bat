@echo off
rem Keo Tha Ebook
rem  - Bam dup: quet Kindle, sau do keo tha file/thu muc sach vao cua so roi bam Enter.
rem  - Keo tha vai file/thu muc vao day: chuyen sach tu may tinh sang Kindle.
rem  - Keo tha NHIEU file cung luc: dung shortcut "Keo tha sach vao day" (tu tao sau lan chay dau),
rem    vi cmd chi nhan toi da ~8000 ky tu va se tu tat neu qua dai.
chcp 65001 >nul
title Keo Tha Ebook
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0KeoThaEbook.ps1" -Pause %*
