import re

filepath = r'c:\Users\RADITYA\one_chronos\chronos_app\lib\attendance_camera_page.dart'
with open(filepath, 'r', encoding='utf-8') as f:
    text = f.read()

# Fix RenderRepaintBoundary cast error
text = text.replace("as RenderRepaintBoundary", "as ui.RenderRepaintBoundary? /* actually we use flutter/rendering RenderRepaintBoundary */")
text = text.replace("as ui.RenderRepaintBoundary?", "as RenderRepaintBoundary?")
if "import 'package:flutter/rendering.dart';" not in text:
    text = text.replace("import 'package:flutter/material.dart';", "import 'package:flutter/material.dart';\nimport 'package:flutter/rendering.dart';")

# Fix _isProcessingVideo references
text = text.replace("(_isTakingPicture || _isProcessingVideo)", "_isTakingPicture")
text = text.replace("(_isTakingPicture || _isRecordingVideo || _isProcessingVideo)", "(_isTakingPicture || _isRecordingVideo)")

# Fix any stray `_isProcessingVideo` in conditionals
text = re.sub(r" \|\| _isProcessingVideo", "", text)
text = re.sub(r"_isProcessingVideo \|\| ", "", text)

with open(filepath, 'w', encoding='utf-8') as f:
    f.write(text)

print("Fixed syntax errors!")
