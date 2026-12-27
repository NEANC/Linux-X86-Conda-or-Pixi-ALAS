"""在挂载了 ALAS 仓库的 Linux 镜像内验证核心运行依赖。"""
import ssl
import sys
from importlib.metadata import distribution, version

import av
import cv2
import numpy as np

from module.ocr.models import OCR_MODEL

assert sys.version_info[:2] == (3, 12)
assert sys.prefix == "/opt/venv"
assert ssl.create_default_context().cert_store_stats()["x509_ca"] > 0
assert cv2.__version__ == "4.11.0"
assert version("mxnet") == "1.9.1+alas2"
assert version("cnocr") == "1.2.3.1+alas2"
assert version("opencv-python-headless") == "4.11.0.86+alas2"
for package in ("av", "numpy", "scipy", "uiautomator2cache"):
    assert "Build: 1alas" in distribution(package).read_text("WHEEL").splitlines(), package

# 按 scrcpy 的输入方式分片解码一帧 32×16 的黑色视频。
data = bytes.fromhex("000000016742c00ada2ec0440000030004000003000a3c489a80"
                     "0000000168ce0fc80000016588843a2628000902c9e0")
codec = av.CodecContext.create("h264", "r")
packets = codec.parse(data[:20]) + codec.parse(data[20:]) + codec.parse()
frame, = [f for packet in packets for f in codec.decode(packet)] + codec.decode()
rgb = frame.to_ndarray(format="rgb24")
assert rgb.shape == (16, 32, 3) and not rgb.any()

# 模拟 ALAS 提交给数字模型的白底窄字图像。
image = np.full((32, 68), 255, dtype=np.uint8)
cv2.putText(image, "123", (2, 26), cv2.FONT_HERSHEY_SIMPLEX, 1, 0, 2, cv2.LINE_AA)
image = cv2.resize(image, (40, 32))
ok, png = cv2.imencode(".png", image)
assert ok and np.array_equal(cv2.imdecode(png, cv2.IMREAD_GRAYSCALE), image)
result = "".join(OCR_MODEL.azur_lane.ocr_for_single_line(image))
assert result == "123", result
print("OCR", result)
