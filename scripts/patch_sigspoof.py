#!/usr/bin/env python3
"""Patch Android 11 (API 30) services.jar for microG Signature Spoofing.

Hooks com/android/server/pm/parsing/PackageInfoUtils.generate(...) via baksmali/smali
to spoof PackageInfo.signatures and PackageInfo.signingInfo strictly for
com.google.android.gms and com.android.vending using the official Google Play Services
certificate (SHA-1: 38918a453d07199354f8b19af05ec6562ced5788).
"""
import hashlib
import os
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

GOOGLE_SIG_HEX = (
    "308204433082032ba003020102020900c2e08746644a308d300d06092a864886f70d01010405003074310b300906035504061302555331133011"
    "0603550408130a43616c69666f726e6961311630140603550407130d4d6f756e7461696e205669657731143012060355040a130b476f6f676c65"
    "20496e632e3110300e060355040b1307416e64726f69643110300e06035504031307416e64726f6964301e170d3038303832313233313333345a"
    "170d3336303130373233313333345a3074310b3009060355040613025553311330110603550408130a43616c69666f726e696131163014060355"
    "0407130d4d6f756e7461696e205669657731143012060355040a130b476f6f676c6520496e632e3110300e060355040b1307416e64726f696431"
    "10300e06035504031307416e64726f696430820120300d06092a864886f70d01010105000382010d00308201080282010100ab562e00d83ba208"
    "ae0a966f124e29da11f2ab56d08f58e2cca91303e9b754d372f640a71b1dcb130967624e4656a7776a92193db2e5bfb724a91e77188b0e6a47a4"
    "3b33d9609b77183145ccdf7b2e586674c9e1565b1f4c6a5955bff251a63dabf9c55c27222252e875e4f8154a645f897168c0b1bfc612eabf7857"
    "69bb34aa7984dc7e2ea2764cae8307d8c17154d7ee5f64a51a44a602c249054157dc02cd5f5c0e55fbef8519fbe327f0b1511692c5a06f19d183"
    "85f5c4dbc2d6b93f68cc2979c70e18ab93866b3bd5db8999552a0e3b4c99df58fb918bedc182ba35e003c1b4b10dd244a8ee24fffd333872ab52"
    "21985edab0fc0d0b145b6aa192858e79020103a381d93081d6301d0603551d0e04160414c77d8cc2211756259a7fd382df6be398e4d786a53081"
    "a60603551d2304819e30819b8014c77d8cc2211756259a7fd382df6be398e4d786a5a178a4763074310b30090603550406130255533113301106"
    "03550408130a43616c69666f726e6961311630140603550407130d4d6f756e7461696e205669657731143012060355040a130b476f6f676c6520"
    "496e632e3110300e060355040b1307416e64726f69643110300e06035504031307416e64726f6964820900c2e08746644a308d300c0603551d13"
    "040530030101ff300d06092a864886f70d010104050003820101006dd252ceef85302c360aaace939bcff2cca904bb5d7a1661f8ae46b2994204"
    "d0ff4a68c7ed1a531ec4595a623ce60763b167297a7ae35712c407f208f0cb109429124d7b106219c084ca3eb3f9ad5fb871ef92269a8be28bf1"
    "6d44c8d9a08e6cb2f005bb3fe2cb96447e868e731076ad45b33f6009ea19c161e62641aa99271dfd5228c5c587875ddb7f452758d661f6cc0ccc"
    "b7352e424cc4365c523532f7325137593c4ae341f4db41edda0d0b1071a7c440f0fe9ea01cb627ca674369d084bd2fd911ff06cdbf2cfa10dc0f"
    "893ae35762919048c7efc64c7144178342f70581c9de573af55b390dd7fdb9418631895d5f759f30112687ff621410c069308a"
)

assert hashlib.sha1(bytes.fromhex(GOOGLE_SIG_HEX)).hexdigest() == "38918a453d07199354f8b19af05ec6562ced5788"

HELPER_SMALI = f"""
.method private static tr10rs1MayFakeSignature(Landroid/content/pm/PackageInfo;)Landroid/content/pm/PackageInfo;
    .locals 5

    if-nez p0, :cond_tr_not_null
    return-object p0

    :cond_tr_not_null
    :try_start_tr0
    iget-object v0, p0, Landroid/content/pm/PackageInfo;->packageName:Ljava/lang/String;
    if-eqz v0, :cond_tr_done

    const-string v1, "com.google.android.gms"
    invoke-virtual {{v1, v0}}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
    move-result v1
    if-nez v1, :cond_tr_match

    const-string v1, "com.android.vending"
    invoke-virtual {{v1, v0}}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
    move-result v1
    if-nez v1, :cond_tr_match

    goto :cond_tr_done

    :cond_tr_match
    iget-object v1, p0, Landroid/content/pm/PackageInfo;->signatures:[Landroid/content/pm/Signature;
    iget-object v2, p0, Landroid/content/pm/PackageInfo;->signingInfo:Landroid/content/pm/SigningInfo;
    if-nez v1, :cond_tr_spoof
    if-eqz v2, :cond_tr_done

    :cond_tr_spoof
    new-instance v3, Landroid/content/pm/Signature;
    const-string v4, "{GOOGLE_SIG_HEX}"
    invoke-direct {{v3, v4}}, Landroid/content/pm/Signature;-><init>(Ljava/lang/String;)V

    const/4 v4, 0x1
    new-array v0, v4, [Landroid/content/pm/Signature;
    const/4 v4, 0x0
    aput-object v3, v0, v4

    if-eqz v1, :cond_tr_check_si
    iput-object v0, p0, Landroid/content/pm/PackageInfo;->signatures:[Landroid/content/pm/Signature;

    :cond_tr_check_si
    if-eqz v2, :cond_tr_done
    new-instance v3, Landroid/content/pm/PackageParser$SigningDetails;
    const/4 v4, 0x3
    invoke-direct {{v3, v0, v4}}, Landroid/content/pm/PackageParser$SigningDetails;-><init>([Landroid/content/pm/Signature;I)V
    new-instance v4, Landroid/content/pm/SigningInfo;
    invoke-direct {{v4, v3}}, Landroid/content/pm/SigningInfo;-><init>(Landroid/content/pm/PackageParser$SigningDetails;)V
    iput-object v4, p0, Landroid/content/pm/PackageInfo;->signingInfo:Landroid/content/pm/SigningInfo;
    :try_end_tr0
    .catchall {{:try_start_tr0 .. :try_end_tr0}} :catchall_tr0

    :cond_tr_done
    return-object p0

    :catchall_tr0
    move-exception v0
    return-object p0
.end method
"""


def patch_smali_file(smali_path: str, class_desc: str, method_prefix: str) -> int:
    src = open(smali_path, "r", encoding="utf-8").read()
    assert "tr10rs1MayFakeSignature" not in src, f"Already patched: {smali_path}"

    lines = src.splitlines(keepends=True)
    out = []
    in_target = False
    hook_count = 0
    for line in lines:
        s = line.strip()
        if s.startswith(".method ") and method_prefix in s and s.endswith(")Landroid/content/pm/PackageInfo;"):
            in_target = True
            out.append(line)
            continue
        if in_target and s == ".end method":
            in_target = False
            out.append(line)
            continue
        if in_target:
            m = re.match(r"^(\s*)return-object\s+([vp]\d+)\s*$", line)
            if m:
                indent, reg = m.group(1), m.group(2)
                out.append(
                    f"{indent}invoke-static/range {{{reg} .. {reg}}}, {class_desc}->tr10rs1MayFakeSignature(Landroid/content/pm/PackageInfo;)Landroid/content/pm/PackageInfo;\n"
                )
                out.append(f"{indent}move-result-object {reg}\n")
                out.append(line)
                hook_count += 1
                continue
        out.append(line)

    assert hook_count >= 1, f"No return-object found in {method_prefix} inside {smali_path}"
    patched = "".join(out) + "\n" + HELPER_SMALI
    open(smali_path, "w", encoding="utf-8", newline="\n").write(patched)
    return hook_count


def main() -> None:
    if len(sys.argv) != 4:
        print(f"Usage: {sys.argv[0]} <services.jar> <baksmali.jar> <smali.jar>", file=sys.stderr)
        sys.exit(2)

    services_jar, baksmali_jar, smali_jar = sys.argv[1:4]
    assert os.path.isfile(services_jar), f"Missing {services_jar}"
    assert os.path.isfile(baksmali_jar), f"Missing {baksmali_jar}"
    assert os.path.isfile(smali_jar), f"Missing {smali_jar}"

    work = tempfile.mkdtemp(prefix="sigspoof_")
    try:
        with zipfile.ZipFile(services_jar, "r") as zin:
            dex_names = sorted(n for n in zin.namelist() if re.fullmatch(r"classes\d*\.dex", n))
            assert dex_names, f"No classes*.dex found inside {services_jar} (dexpreopt stripped?)"
            for dn in dex_names:
                zin.extract(dn, work)

        target_dex = None
        target_smali = None
        target_class = None
        target_method = None

        candidates = [
            ("com/android/server/pm/parsing/PackageInfoUtils.smali", "Lcom/android/server/pm/parsing/PackageInfoUtils;", " generate("),
            ("com/android/server/pm/PackageManagerService.smali", "Lcom/android/server/pm/PackageManagerService;", " generatePackageInfo("),
        ]

        for dn in dex_names:
            dex_path = os.path.join(work, dn)
            smali_dir = os.path.join(work, f"out_{dn}")
            subprocess.run(
                ["java", "-jar", baksmali_jar, "d", "-a", "30", "-o", smali_dir, dex_path],
                check=True,
            )
            for rel_smali, cdesc, mpref in candidates:
                cand_path = os.path.join(smali_dir, rel_smali)
                if os.path.isfile(cand_path):
                    txt = open(cand_path, "r", encoding="utf-8").read()
                    if mpref in txt:
                        target_dex = (dn, smali_dir)
                        target_smali = cand_path
                        target_class = cdesc
                        target_method = mpref
                        break
            if target_dex:
                break

        assert target_dex is not None, "Could not locate PackageInfoUtils.generate or PackageManagerService.generatePackageInfo in services.jar!"
        dn, smali_dir = target_dex
        hooks = patch_smali_file(target_smali, target_class, target_method)
        print(f"Patched {target_class}{target_method} in {dn} ({hooks} return hook(s))")

        new_dex = os.path.join(work, f"patched_{dn}")
        subprocess.run(
            ["java", "-jar", smali_jar, "a", "-a", "30", "-o", new_dex, smali_dir],
            check=True,
        )
        assert os.path.isfile(new_dex) and os.path.getsize(new_dex) > 0

        new_jar = services_jar + ".sigspoof.tmp"
        with zipfile.ZipFile(services_jar, "r") as zin, zipfile.ZipFile(new_jar, "w") as zout:
            for item in zin.infolist():
                if item.filename == dn:
                    zi = zipfile.ZipInfo(dn)
                    zi.compress_type = zipfile.ZIP_STORED
                    zout.writestr(zi, open(new_dex, "rb").read())
                else:
                    zi = zipfile.ZipInfo(item.filename)
                    zi.compress_type = item.compress_type
                    zout.writestr(zi, zin.read(item.filename))

        os.replace(new_jar, services_jar)
        os.chmod(services_jar, 0o644)
        print(f"Successfully wrote signature-spoofing patched {services_jar} ({os.path.getsize(services_jar)} bytes)")
    finally:
        shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    main()
