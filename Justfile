import "just/Justfile"

# Check all template flakes
[group('repository')]
check-templates:
    check

# Build all default template shells
[group('repository')]
build-templates:
    build

# Check Nix formatting
[group('repository')]
check-format:
    check-formatting
