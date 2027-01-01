.PHONY: check app art dmg integrated oss-sources source-candidate oss-audit release-check history-check

history-check:
	python3 -B tools/history_review.py

oss-sources:
	python3 -B tools/oss_sources.py --fetch

source-candidate:
	python3 -B tools/oss_sources.py --candidate

oss-audit:
	python3 -B tools/oss_audit.py

# No publication action or override until all vendor and source holds close.
release-check:
	python3 -B tools/oss_audit.py --public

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
