package io.github.projectunified.faststats.build;

import org.objectweb.asm.ClassReader;
import org.objectweb.asm.ClassWriter;
import org.objectweb.asm.tree.AnnotationNode;
import org.objectweb.asm.tree.ClassNode;
import org.objectweb.asm.tree.FieldNode;
import org.objectweb.asm.tree.MethodNode;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;
import java.util.List;
import java.util.jar.JarEntry;
import java.util.jar.JarInputStream;
import java.util.jar.JarOutputStream;

/**
 * Strips JvmDowngrader's metadata annotations from a downgraded jar.
 *
 * <p>The annotations reference the unshaded {@code xyz.wagyourtail.jvmdg} API
 * and are not used at runtime. Other annotations (such as Bukkit's
 * {@code @EventHandler}) are preserved.</p>
 *
 * <p>Usage: {@code java -cp faststats-jar-processor.jar io.github.projectunified.faststats.build.AnnotationStripper <input.jar>}</p>
 */
public final class AnnotationStripper {
    private static final String PREFIX = "Lxyz/wagyourtail/jvmdg/";

    private AnnotationStripper() {
    }

    public static void main(final String[] args) throws IOException {
        if (args.length != 1) {
            System.err.println("Usage: java -cp faststats-jar-processor.jar " + AnnotationStripper.class.getName() + " <input.jar>");
            System.exit(1);
        }
        final File inputFile = new File(args[0]);
        if (!inputFile.isFile()) return;

        final File output = new File(inputFile.getParentFile(), inputFile.getName() + ".stripped");
        int strippedClasses = 0;
        try (final JarInputStream in = new JarInputStream(new FileInputStream(inputFile));
             final JarOutputStream out = new JarOutputStream(new FileOutputStream(output), in.getManifest())) {
            JarEntry entry;
            while ((entry = in.getNextJarEntry()) != null) {
                byte[] bytes = readAll(in);
                if (entry.getName().endsWith(".class")) {
                    final byte[] transformed = transform(bytes);
                    if (transformed != bytes) {
                        bytes = transformed;
                        strippedClasses++;
                    }
                }
                final JarEntry copy = new JarEntry(entry.getName());
                copy.setTime(entry.getTime());
                out.putNextEntry(copy);
                out.write(bytes);
                out.closeEntry();
            }
        }
        Files.move(output.toPath(), inputFile.toPath(), StandardCopyOption.REPLACE_EXISTING);
        System.out.println("Stripped jvmdg annotations from " + strippedClasses + " classes in " + inputFile.getName());
    }

    private static byte[] transform(final byte[] bytes) {
        final ClassNode node = new ClassNode();
        new ClassReader(bytes).accept(node, 0);

        boolean changed = strip(node.visibleAnnotations)
                | strip(node.invisibleAnnotations)
                | strip(node.visibleTypeAnnotations)
                | strip(node.invisibleTypeAnnotations);
        for (final FieldNode field : node.fields) {
            changed |= strip(field.visibleAnnotations)
                    | strip(field.invisibleAnnotations)
                    | strip(field.visibleTypeAnnotations)
                    | strip(field.invisibleTypeAnnotations);
        }
        for (final MethodNode method : node.methods) {
            changed |= strip(method.visibleAnnotations)
                    | strip(method.invisibleAnnotations)
                    | strip(method.visibleTypeAnnotations)
                    | strip(method.invisibleTypeAnnotations)
                    | strip(method.visibleLocalVariableAnnotations)
                    | strip(method.invisibleLocalVariableAnnotations);
            changed |= stripParameterAnnotations(method.visibleParameterAnnotations)
                    | stripParameterAnnotations(method.invisibleParameterAnnotations);
        }
        if (!changed) return bytes;

        final ClassWriter writer = new ClassWriter(0);
        node.accept(writer);
        return writer.toByteArray();
    }

    private static <T extends AnnotationNode> boolean strip(final List<T> annotations) {
        if (annotations == null || annotations.isEmpty()) return false;
        return annotations.removeIf(annotation -> annotation.desc != null && annotation.desc.startsWith(PREFIX));
    }

    private static boolean stripParameterAnnotations(final List<AnnotationNode>[] annotations) {
        if (annotations == null) return false;
        boolean changed = false;
        for (final List<AnnotationNode> parameter : annotations) {
            changed |= strip(parameter);
        }
        return changed;
    }

    private static byte[] readAll(final InputStream in) throws IOException {
        final ByteArrayOutputStream out = new ByteArrayOutputStream();
        final byte[] buffer = new byte[8192];
        int read;
        while ((read = in.read(buffer)) != -1) out.write(buffer, 0, read);
        return out.toByteArray();
    }
}
