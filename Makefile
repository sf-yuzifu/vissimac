.PHONY: check app art

check:
	python3 -B -m unittest discover -s tests -v

app:
	python3 -B tools/build.py

art:
	mkdir -p build
	swift packaging/InstallerArt.swift packaging/Interchange.jpg build/1.tiff build/2.tiff
	tiffutil -cathidpicheck build/1.tiff build/2.tiff -out build/background.tiff
