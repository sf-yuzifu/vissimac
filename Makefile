.PHONY: check app art dmg integrated

integrated:
	bash scripts/build-extractor.sh
	bash scripts/build-wine-core.sh
	python3 -B tools/build.py --integrated

check:
	python3 -B -m unittest discover -s tests -v

app:
	python3 -B tools/build.py

dmg:
	python3 -B tools/dmg.py

art:
	mkdir -p build
	swift packaging/InstallerArt.swift packaging/Interchange.jpg build/1.tiff build/2.tiff
	tiffutil -cathidpicheck build/1.tiff build/2.tiff -out build/background.tiff
