%define _binary_payload w7.xzdio
%define _source_payload w7.xzdio
%define _build_id_links none
%define debug_package %{nil}
%define __strip /bin/true
%define __brp_check_rpaths %{nil}
%define __brp_mangle_shebangs %{nil}
%define __brp_python_bytecompile %{nil}
%define __brp_compress %{nil}
%define __os_install_post %{nil}

Name:           harbour-mefish
Version:        2.0.0
Release:        1
Summary:        Nokia N9 MeeGo 1.2 Harmattan Swipe UI Shell for Sailfish OS
License:        MIT
BuildArch:      aarch64
AutoReqProv:    no

Requires:       libc.so.6(GLIBC_2.38)(64bit)
Requires:       libQt5Core.so.5()(64bit)
Requires:       libQt5Gui.so.5()(64bit)
Requires:       libQt5Network.so.5()(64bit)
Requires:       libQt5Qml.so.5()(64bit)
Requires:       libQt5Quick.so.5()(64bit)
Requires:       libdbus-1.so.3()(64bit)
Requires:       qt5-qtgraphicaleffects

%description
MeFish 2.0 brings a full MeeGo 1.2 Harmattan Swipe UI/UX shell to Sailfish OS
while preserving 100% native Sailfish Silica and SailDroid Android application
compatibility. Includes 3-panel Harmattan Home (Applications, MRU Overview with
live Wayland windows + SFOS Cover fallback + Cover Actions, Today with Calendar
Agenda/Alarms/Notifications/Open-Meteo Weather/Feeds), 1:1 finger-tracking edge
swipe & launch zoom choreography, Harmattan sysuid Status Indicator Menu, dark
MBanner notification popups, top Volume strip & Power menu, Harmattan Lock Screen,
bilingual zh_CN/en_US UI, and non-destructive mount --bind Lipstick overlays.

%prep
# Staged externally by scripts/build-rpm.sh

%build
# Compiled externally by scripts/build-rpm.sh

%install
rm -rf %{buildroot}
mkdir -p %{buildroot}
cp -a %{stage_dir}/* %{buildroot}/

%post
if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database -q %{_datadir}/applications || :
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -q -t -f %{_datadir}/icons/hicolor || :
fi

%preun
if [ "$1" -eq 0 ] && [ -x /usr/bin/mefish-ctl ]; then
    /usr/bin/mefish-ctl uninstall-hook >/dev/null 2>&1 || :
fi

%postun
if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database -q %{_datadir}/applications || :
fi

%files
%defattr(-,root,root,-)
%{_bindir}/harbour-mefish
%{_bindir}/mefish-ctl
/usr/lib64/qt5/qml/MeFish/libmefishplugin.so
/usr/lib64/qt5/qml/MeFish/qmldir
%{_datadir}/applications/harbour-mefish.desktop
%{_datadir}/icons/hicolor/86x86/apps/harbour-mefish.png
%{_datadir}/icons/hicolor/108x108/apps/harbour-mefish.png
%{_datadir}/icons/hicolor/128x128/apps/harbour-mefish.png
%{_datadir}/icons/hicolor/172x172/apps/harbour-mefish.png
%{_datadir}/harbour-mefish
