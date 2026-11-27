import sys, subprocess

out_base = sys.argv[1] if len(sys.argv) > 1 else 'snap'
raw_path = f'/home/ubuntu/work/{out_base}.raw'
ppm_path = f'/home/ubuntu/work/{out_base}.ppm'

subprocess.run(['adb', '-s', '127.0.0.1:5556', 'shell', 'screencap', '/sdcard/screen_tmp.raw'], check=True)
d = subprocess.run(['adb', '-s', '127.0.0.1:5556', 'exec-out', 'cat', '/sdcard/screen_tmp.raw'], capture_output=True).stdout
with open(raw_path, 'wb') as f:
    f.write(d)

w = int.from_bytes(d[0:4], 'little')
h = int.from_bytes(d[4:8], 'little')
fmt = int.from_bytes(d[8:12], 'little')
# Android 11 screencap header is 12 or 16 bytes. Let's detect:
# if len(d) == 16 + w*h*4, offset is 16. If 12 + w*h*4, offset is 12.
offset = 16 if len(d) >= 16 + w*h*4 else 12
raw_rgba = d[offset:offset + w*h*4]

rgb = bytearray(w * h * 3)
rgb[0::3] = raw_rgba[0::4]
rgb[1::3] = raw_rgba[1::4]
rgb[2::3] = raw_rgba[2::4]

header = f'P6\n{w} {h}\n255\n'.encode()
with open(ppm_path, 'wb') as f:
    f.write(header + rgb)
print(f'Captured {w}x{h} format={fmt} offset={offset} to {ppm_path}')
