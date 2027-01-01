SHELL := /usr/bin/env bash

.PHONY: all
all: ramdisk.dmg

jbinit: src/jbinit.c
	xcrun -sdk iphoneos clang -Os -e __dyld_start -Wl,-dylinker -Wl,-dylinker_install_name,/usr/lib/dyld -nostdlib -static -Wl,-fatal_warnings -Wl,-dead_strip -Wl,-Z --target=arm64-apple-ios12.0 -std=gnu17 -flto -ffreestanding -U__nonnull -nostdlibinc -fno-stack-protector src/jbinit.c src/printf.c -o jbinit
	mv jbinit com.apple.dyld
	ldid -S com.apple.dyld
	mv com.apple.dyld jbinit

jbloader: src/jbloader.c ent.xml
	xcrun -sdk iphoneos clang -arch arm64 -Os -Wall -Wextra -funsigned-char -Wno-unused-parameter -pthread src/jbloader.c -o jbloader
	ldid -Sent.xml jbloader

jb.dylib: src/jb.c
	xcrun -sdk iphoneos clang -arch arm64 -Os -Wall -Wextra -Wno-unused-parameter -shared src/jb.c -o jb.dylib
	ldid -S jb.dylib

ramdisk.dmg: jbinit jbloader jb.dylib
	rm -f ramdisk.dmg
	sudo rm -rf ramdisk
	mkdir -p ramdisk
	mkdir -p ramdisk/{private,sbin,usr/lib}
	ln -s private/etc ramdisk/etc
	ln -s private/var ramdisk/var
	ln -s private/var/tmp ramdisk/tmp
	ln -s /jbloader ramdisk/sbin/launchd
	mkdir -p ramdisk/usr/lib
	cp jbinit ramdisk/usr/lib/dyld
	cp jbloader ramdisk/jbloader
	cp jb.dylib ramdisk/jb.dylib
	cp gestaltpatcher ramdisk/gestaltpatcher
	sudo gchown -R 0:0 ramdisk
	sudo hdiutil create -size 3m -layout NONE -format UDRW -uid 0 -gid 0 -srcfolder ./ramdisk -fs HFS+ -volname jbinitrd ./ramdisk.dmg

clean:
	rm -f jbinit jbloader jb.dylib ramdisk.dmg
	sudo rm -rf ramdisk
	rm -f ramdisk.img4

.PHONY: all clean
