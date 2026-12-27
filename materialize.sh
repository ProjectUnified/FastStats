#!/bin/sh
# Materializes upstream module sources into $GITFILE_DEST for gitfile.
set -eu

MODULES="core config bukkit bungeecord hytale minestom nukkit sponge velocity"

for module in $MODULES; do
    src="$GITFILE_UPSTREAM/$module/src"
    dest="$GITFILE_DEST/$module/src"
    rm -rf "$dest"
    if [ -d "$src" ]; then
        mkdir -p "$dest"
        cp -a "$src/." "$dest/"
    fi
    if [ -d "$dest" ]; then
        find "$dest" -name module-info.java -delete
    fi
done

core_java="$GITFILE_DEST/core/src/main/java/dev/faststats"

# Attributes are a separate module instead of living in core.
rm -rf "$GITFILE_DEST/attributes/src"
mkdir -p "$GITFILE_DEST/attributes/src/main/java/dev/faststats"
mv "$core_java/Attributes.java" "$GITFILE_DEST/attributes/src/main/java/dev/faststats/Attributes.java"
mv "$core_java/SimpleAttributes.java" "$GITFILE_DEST/attributes/src/main/java/dev/faststats/SimpleAttributes.java"

move_to_module() {
    package="$1"
    module_dir="$2"
    file="$3"
    mkdir -p "$module_dir"
    sed "s|^package dev\\.faststats;|package ${package};|" \
        "$core_java/$file.java" > "$module_dir/$file.java"
    rm -f "$core_java/$file.java"
}

# Error tracking is a separate module instead of living in core.
error_dir="$GITFILE_DEST/error-tracker/src/main/java/dev/faststats/errortracker"
rm -rf "$GITFILE_DEST/error-tracker/src/main"
for file in ErrorHelper ErrorTracker ErrorTrackerService SimpleErrorTracker \
            SimpleErrorTrackerService SimpleTrackedError TrackedError; do
    move_to_module "dev.faststats.errortracker" "$error_dir" "$file"
done

# Feature flags are a separate module instead of living in core.
flag_dir="$GITFILE_DEST/feature-flag/src/main/java/dev/faststats/featureflag"
rm -rf "$GITFILE_DEST/feature-flag/src/main"
for file in FeatureFlag FeatureFlagService SimpleFeatureFlag SimpleFeatureFlagService; do
    move_to_module "dev.faststats.featureflag" "$flag_dir" "$file"
done

# Feature tests live in their own modules.
rm -f "$GITFILE_DEST/core/src/test/java/dev/faststats/AnonymizationTest.java" \
      "$GITFILE_DEST/core/src/test/java/dev/faststats/ErrorReportContextTest.java" \
      "$GITFILE_DEST/core/src/test/java/dev/faststats/ErrorTrackerTest.java" \
      "$GITFILE_DEST/core/src/test/java/dev/faststats/FeatureFlagTest.java"

if [ -d "$GITFILE_ROOT/overlays" ]; then
    cp -a "$GITFILE_ROOT/overlays/." "$GITFILE_DEST/"
fi
