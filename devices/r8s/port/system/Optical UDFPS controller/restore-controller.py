#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Restore the permission-checked AOSP registration removed from the donor."""

import re
import sys
from pathlib import Path

METHOD = re.compile(
    r"^\.method public setUdfpsOverlayController"
    r"\(Landroid/hardware/fingerprint/IUdfpsOverlayController;\)V\n"
    r"    \.locals 0\n"
    r"(?P<guard>(?:[ \t]*(?:\.(?:param|line)[^\n]*)?\n)*"
    r"    invoke-super \{p0\}, "
    r"Landroid/hardware/fingerprint/IFingerprintService\$Stub;"
    r"->setUdfpsOverlayController_enforcePermission\(\)V\n)"
    r"(?:[ \t]*(?:\.line \d+)?\n)*    return-void\n\.end method$",
    re.MULTILINE,
)

REGISTER = """
    iget-object v0, p0, Lcom/android/server/biometrics/sensors/fingerprint/FingerprintService$1;->this$0:Lcom/android/server/biometrics/sensors/fingerprint/FingerprintService;
    invoke-static {v0}, Lcom/android/server/biometrics/sensors/fingerprint/FingerprintService;->-$$Nest$fgetmRegistry(Lcom/android/server/biometrics/sensors/fingerprint/FingerprintService;)Lcom/android/server/biometrics/sensors/fingerprint/FingerprintServiceRegistry;
    move-result-object v0
    invoke-virtual {v0}, Lcom/android/server/biometrics/sensors/fingerprint/FingerprintServiceRegistry;->getProviders()Ljava/util/List;
    move-result-object v0
    invoke-interface {v0}, Ljava/util/List;->iterator()Ljava/util/Iterator;
    move-result-object v0

    :next_provider
    invoke-interface {v0}, Ljava/util/Iterator;->hasNext()Z
    move-result v1
    if-eqz v1, :done
    invoke-interface {v0}, Ljava/util/Iterator;->next()Ljava/lang/Object;
    move-result-object v1
    check-cast v1, Lcom/android/server/biometrics/sensors/fingerprint/ServiceProvider;
    invoke-interface {v1, p1}, Lcom/android/server/biometrics/sensors/fingerprint/ServiceProvider;->setUdfpsOverlayController(Landroid/hardware/fingerprint/IUdfpsOverlayController;)V
    goto :next_provider

    :done
    return-void
.end method"""


def restore(match: re.Match[str]) -> str:
    header = match[0].split("\n", 1)[0]
    return f"{header}\n    .locals 2\n{match['guard']}{REGISTER}"


def main() -> None:
    path = Path(sys.argv[1])
    original = path.read_text(encoding="utf-8")
    patched, count = METHOD.subn(restore, original)
    if count != 1:
        raise SystemExit("Expected exactly one permission-checked UDFPS registration stub.")
    path.write_text(patched, encoding="utf-8")


if __name__ == "__main__":
    main()
