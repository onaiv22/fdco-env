from pathlib import Path

replacements = {
    'aws_internet_gateway.network': 'aws_internet_gateway.transit',
    'aws_route.network_internet': 'aws_route.transit_internet',
    'aws_route_table_association.network_public_a': 'aws_route_table_association.transit_public_a',
    'aws_route_table_association.network_network_tgw_a': 'aws_route_table_association.transit_tgw_a',
    'aws_eip.network_nat': 'aws_eip.transit_nat',
    'aws_route.network_tgw_to_nat': 'aws_route.transit_tgw_to_nat',
}

for file in Path(".").glob("*.tf"):
    content = file.read_text()
    updated = content

    for old, new in replacements.items():
        updated = updated.replace(old, new)

    if updated != content:
        file.write_text(updated)
        print(f"Updated: {file}")