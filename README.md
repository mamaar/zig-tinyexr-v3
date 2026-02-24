# zig-tinyexr

Zig bindings for [tinyexr](https://github.com/syoyo/tinyexr), a library for reading and writing OpenEXR images.

## Overview

OpenEXR is a high-dynamic-range image format widely used in visual effects, animation, and photography. This library provides an idiomatic Zig interface to the tinyexr C API, converting C error codes into Zig error unions and exposing typed wrappers around contexts, data sources, and decoders.

## Usage

### Reading from memory

Create a `DataSource` from an in-memory EXR buffer, then decode it through a `Context` and `Decoder`.

```zig
const tinyexr = @import("tinyexr");

// Create a context
const ctx = try tinyexr.Context.create();
defer ctx.deinit();

// Create a data source from memory
const ds = try tinyexr.DataSource.fromMemory(exr_bytes);
defer ds.deinit();

// Create a decoder and parse the header
const dec = try tinyexr.Decoder.create(ctx, ds);
defer dec.deinit();

try dec.parseHeader();
```

### Error handling

All functions return Zig error unions. The full set of EXR error codes is mapped to `ExrError`:

```zig
const dec = tinyexr.Decoder.create(ctx, ds) catch |err| switch (err) {
    error.InvalidMagic => // not an EXR file
    error.UnsupportedFormat => // unsupported EXR variant
    else => return err,
};
```
