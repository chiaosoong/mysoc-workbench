# bin2mem.py
with open("boot.bin", "rb") as f:
    data = f.read()

# pad to 4 bytes
while len(data) % 4 != 0:
    data += b'\x00'

with open("boot.mem", "w") as f:
    for i in range(0, len(data), 4):
        w = data[i] | (data[i+1] << 8) | (data[i+2] << 16) | (data[i+3] << 24)
        f.write(f"{w:08x}\n")
