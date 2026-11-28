"""Checks locais sobre o ARM JSON gerado pela compilação real de Bicep."""

import ipaddress
import json
import unittest
from collections import Counter
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
TEMPLATE_PATH = ROOT / "cloud" / "foundation.json"
PARAMETERS_PATH = ROOT / "cloud" / "lab.parameters.json"
NSG_ID = "[resourceId('Microsoft.Network/networkSecurityGroups', parameters('networkSecurityGroupName'))]"
VNET_ID = "[resourceId('Microsoft.Network/virtualNetworks', parameters('virtualNetworkName'))]"
EXPECTED_PARAMETERS = {
    "location", "virtualNetworkName", "networkSecurityGroupName", "subnetName",
    "virtualNetworkAddressPrefix", "subnetAddressPrefix", "owner", "environment", "costCenter",
}


def walk(value):
    yield value
    if isinstance(value, dict):
        for child in value.values():
            yield from walk(child)
    elif isinstance(value, list):
        for child in value:
            yield from walk(child)


class CloudTemplateTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        # Ausência do artefato deve falhar: estes testes não fabricam ou compilam um substituto.
        cls.template = json.loads(TEMPLATE_PATH.read_text(encoding="utf-8-sig"))
        cls.example_parameters = json.loads(PARAMETERS_PATH.read_text(encoding="utf-8-sig"))
        cls.resources = cls.template["resources"]
        cls.nsg = next(resource for resource in cls.resources if resource["type"] == "Microsoft.Network/networkSecurityGroups")
        cls.vnet = next(resource for resource in cls.resources if resource["type"] == "Microsoft.Network/virtualNetworks")

    def test_resource_group_scope_and_real_compiler_metadata(self):
        self.assertEqual(self.template["$schema"], "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#")
        generator = self.template["metadata"]["_generator"]
        self.assertEqual(generator["name"], "bicep")
        self.assertTrue(generator["version"].startswith("0.49.2."))
        self.assertTrue(generator["templateHash"].isdigit())
        self.assertTrue((ROOT / "cloud" / "foundation.bicep").is_file())

    def test_exactly_one_vnet_and_one_nsg_with_pinned_api_versions(self):
        self.assertEqual(len(self.resources), 2)
        resource_nodes = [node for node in walk(self.template) if isinstance(node, dict) and "type" in node and "apiVersion" in node]
        self.assertEqual(Counter(node["type"] for node in resource_nodes), {
            "Microsoft.Network/virtualNetworks": 1,
            "Microsoft.Network/networkSecurityGroups": 1,
        })
        self.assertTrue(all(node["apiVersion"] == "2024-05-01" for node in resource_nodes))
        self.assertTrue(all(node["location"] == "[parameters('location')]" for node in resource_nodes))

    def test_no_compute_public_ip_or_secret_fields(self):
        forbidden_keys = {"adminpassword", "password", "clientsecret", "privatekey", "secret", "secrets", "sshpublickeys", "keyvaultreference", "accesstoken", "refreshtoken"}
        for node in walk(self.template):
            if isinstance(node, dict):
                self.assertFalse({key.lower() for key in node} & forbidden_keys)
                if "apiVersion" in node and "type" in node:
                    self.assertFalse(node["type"].lower().startswith("microsoft.compute/"))
                    self.assertNotEqual(node["type"].lower(), "microsoft.network/publicipaddresses")
        for parameter in self.template["parameters"].values():
            self.assertNotIn(parameter["type"].lower(), {"securestring", "secureobject"})

    def test_required_governance_tags_are_consistent_and_parameterized(self):
        tags = self.template["variables"]["governanceTags"]
        self.assertEqual(tags, {
            "owner": "[parameters('owner')]",
            "environment": "[parameters('environment')]",
            "costCenter": "[parameters('costCenter')]",
        })
        self.assertTrue(all(resource["tags"] == "[variables('governanceTags')]" for resource in self.resources))
        self.assertEqual(self.template["outputs"]["appliedTags"]["value"], "[variables('governanceTags')]")

    def test_subnet_is_associated_with_nsg_and_has_dependency(self):
        subnets = self.vnet["properties"]["subnets"]
        self.assertEqual(len(subnets), 1)
        self.assertEqual(subnets[0]["name"], "[parameters('subnetName')]")
        properties = subnets[0]["properties"]
        self.assertEqual(properties["addressPrefix"], "[parameters('subnetAddressPrefix')]")
        self.assertEqual(properties["networkSecurityGroup"]["id"], NSG_ID)
        self.assertEqual(self.vnet["dependsOn"], [NSG_ID])
        self.assertEqual(self.vnet["properties"]["addressSpace"]["addressPrefixes"], ["[parameters('virtualNetworkAddressPrefix')]"])

    def test_explicit_inbound_internet_deny_rule_and_no_custom_allow(self):
        rules = self.nsg["properties"]["securityRules"]
        self.assertEqual(len(rules), 1)
        self.assertEqual(rules[0]["name"], "Deny-Internet-Inbound")
        properties = rules[0]["properties"]
        self.assertEqual(properties["direction"], "Inbound")
        self.assertEqual(properties["access"], "Deny")
        self.assertEqual(properties["sourceAddressPrefix"], "Internet")
        self.assertEqual(properties["destinationAddressPrefix"], "*")
        self.assertEqual(properties["sourcePortRange"], "*")
        self.assertEqual(properties["destinationPortRange"], "*")
        self.assertEqual(properties["protocol"], "*")
        self.assertEqual(properties["priority"], 100)

    def test_parameters_are_described_with_fictional_defaults(self):
        parameters = self.template["parameters"]
        self.assertEqual(set(parameters), EXPECTED_PARAMETERS)
        self.assertTrue(all(parameter["type"] == "string" for parameter in parameters.values()))
        self.assertTrue(all(parameter["metadata"]["description"].strip() for parameter in parameters.values()))
        self.assertEqual(parameters["location"]["defaultValue"], "[resourceGroup().location]")
        self.assertEqual(parameters["owner"]["defaultValue"], "fictional-owner")
        self.assertEqual(parameters["costCenter"]["defaultValue"], "CC-LAB-001")
        self.assertEqual(parameters["environment"]["defaultValue"], "lab")
        self.assertEqual(parameters["environment"]["allowedValues"], ["lab", "sandbox"])

    def test_default_address_plan_is_rfc1918_and_subnet_is_contained(self):
        parameters = self.template["parameters"]
        vnet = ipaddress.IPv4Network(parameters["virtualNetworkAddressPrefix"]["defaultValue"], strict=True)
        subnet = ipaddress.IPv4Network(parameters["subnetAddressPrefix"]["defaultValue"], strict=True)
        rfc1918 = [ipaddress.IPv4Network(prefix) for prefix in ("10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16")]
        self.assertTrue(any(vnet.subnet_of(private) for private in rfc1918))
        self.assertTrue(any(subnet.subnet_of(private) for private in rfc1918))
        self.assertTrue(subnet.subnet_of(vnet))
        self.assertEqual(str(vnet), "10.42.0.0/16")
        self.assertEqual(str(subnet), "10.42.1.0/24")

    def test_outputs_expose_reviewable_ids_region_address_plan_and_tags(self):
        outputs = self.template["outputs"]
        self.assertEqual(set(outputs), {"virtualNetworkId", "networkSecurityGroupId", "subnetId", "region", "privateAddressPlan", "appliedTags"})
        self.assertEqual(outputs["virtualNetworkId"], {"type": "string", "value": VNET_ID})
        self.assertEqual(outputs["networkSecurityGroupId"], {"type": "string", "value": NSG_ID})
        self.assertEqual(outputs["subnetId"]["type"], "string")
        self.assertIn("/subnets/", outputs["subnetId"]["value"])
        self.assertIn("parameters('subnetName')", outputs["subnetId"]["value"])
        self.assertEqual(outputs["region"], {"type": "string", "value": "[parameters('location')]"})
        self.assertEqual(outputs["privateAddressPlan"], {
            "type": "object",
            "value": {"virtualNetwork": "[parameters('virtualNetworkAddressPrefix')]", "subnet": "[parameters('subnetAddressPrefix')]"},
        })
        self.assertEqual(outputs["appliedTags"]["type"], "object")

    def test_compiled_example_parameters_are_complete_and_fictional(self):
        parameters = self.example_parameters["parameters"]
        self.assertEqual(set(parameters), EXPECTED_PARAMETERS)
        self.assertEqual(parameters["location"]["value"], "brazilsouth")
        self.assertEqual(parameters["owner"]["value"], "fictional-owner")
        self.assertEqual(parameters["costCenter"]["value"], "CC-LAB-001")
        self.assertEqual(parameters["environment"]["value"], "lab")
        self.assertEqual(parameters["virtualNetworkAddressPrefix"]["value"], "10.42.0.0/16")
        self.assertEqual(parameters["subnetAddressPrefix"]["value"], "10.42.1.0/24")
        self.assertTrue(all(set(parameter) == {"value"} for parameter in parameters.values()))


if __name__ == "__main__":
    unittest.main()
