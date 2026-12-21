import json
import os
import sys


def check(ok):
    if not ok:
        sys.exit("Unsafe rollback plan or target already deployed")


def clean(obj):
    for key in (
        "latest_revision_name",
        "latest_revision_fqdn",
        "outbound_ip_addresses",
    ):
        obj.pop(key, None)
    return obj


def unknown(value):
    if isinstance(value, dict):
        return any(map(unknown, value.values()))
    if isinstance(value, list):
        return any(map(unknown, value))
    return value is True


plan = json.load(sys.stdin)

changes = [
    resource
    for resource in plan["resource_changes"]
    if resource["mode"] == "managed" and resource["change"]["actions"] != ["no-op"]
]

check(len(changes) == 1 and changes[0]["address"] == "azurerm_container_app.main")

change = changes[0]["change"]

check(change["actions"] == ["update"] and not unknown(clean(change["after_unknown"])))

before = clean(change["before"])
after = clean(change["after"])

check(before["name"] == "ca-exam-results")
check(before["resource_group_name"] == "CAPGEMINI-INTERVIEW")

(container,) = before["template"][0]["container"]

(version,) = [item for item in container["env"] if item["name"] == "APP_VERSION"]

image = os.environ["TF_VAR_container_image"]

check(container["image"] != image)

container["image"] = image
version["value"] = image.rsplit(":", 1)[1]

check(before == after)

print("Rollback plan successfully validated.")
print("Only the container image and application version will change.")
