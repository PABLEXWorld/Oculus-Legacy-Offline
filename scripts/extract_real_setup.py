#!/bin/python
import pefile
import struct

def get_rdata(setup):
    for section in setup.sections:
        name = section.Name.rstrip(b'\x00').decode()

        if name == '.rdata':
            return section.get_data()

    raise Exception(".rdata section not found in Setup.exe")

def find_first_pe(rdata):
  offset = 0
  while True:
    offset = rdata.find(b"MZ", offset)

    if offset == -1:
      raise Exception("Couldn't find PE header in Setup.exe's .rdata section")

    return offset

def get_pe_disk_size(_setup):
    size = _setup.OPTIONAL_HEADER.SizeOfHeaders

    for section in _setup.sections:
        if section.SizeOfRawData > 0:
            section_end = section.PointerToRawData + section.SizeOfRawData
            if section_end > size:
                size = section_end

    _setup.close()
    return size

try:
  setup = pefile.PE("Setup.exe")
except FileNotFoundError:
  print("extract_real_setup.py: Quick & dirty heuristic to extract _Setup")
  print("Probably works with other similar basic self-extracting executables")
  print("Unnecessary given you can just run the program and find the embedded executable at %TEMP%\\OculusSetup-<random GUID> while it's running.")
  print()
  print("Usage: drop the Oculus/Meta Horizon Link Setup.exe on the same folder, then run me again.")
  exit()

print("Found Setup.exe. Extracting _Setup...")
rdata = get_rdata(setup)
offset = find_first_pe(rdata)
_setup = pefile.PE(data=rdata[offset:])
size = get_pe_disk_size(_setup)
_setup = rdata[offset:offset+size]
with open("_Setup.exe", "wb") as f:
    f.write(_setup)
print("Done!")