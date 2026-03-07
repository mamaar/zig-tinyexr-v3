const tinyexr = @cImport({
    @cInclude("tinyexr_c.h");
});

const std = @import("std");
const testing = std.testing;

pub const Version = .{
    .major = tinyexr.TINYEXR_C_API_VERSION_MAJOR,
    .minor = tinyexr.TINYEXR_C_API_VERSION_MINOR,
    .patch = tinyexr.TINYEXR_C_API_VERSION_PATCH,
    .apiVersion = tinyexr.TINYEXR_C_API_VERSION,
};

pub const Result = enum(c_int) {
    Success = tinyexr.EXR_SUCCESS,

    Incomplete = tinyexr.EXR_INCOMPLETE,
    WouldBlock = tinyexr.EXR_WOULD_BLOCK,
    Suspended = tinyexr.EXR_SUSPENDED,

    InvalidHandle = tinyexr.EXR_ERROR_INVALID_HANDLE,
    InvalidArgument = tinyexr.EXR_ERROR_INVALID_ARGUMENT,
    OutOfMemory = tinyexr.EXR_ERROR_OUT_OF_MEMORY,
    InvalidMagic = tinyexr.EXR_ERROR_INVALID_MAGIC,
    InvalidVersion = tinyexr.EXR_ERROR_INVALID_VERSION,
    InvalidData = tinyexr.EXR_ERROR_INVALID_DATA,
    UnsupportedFormat = tinyexr.EXR_ERROR_UNSUPPORTED_FORMAT,
    UnsupportedCompression = tinyexr.EXR_ERROR_UNSUPPORTED_COMPRESSION,
    DecompressionFailed = tinyexr.EXR_ERROR_DECOMPRESSION_FAILED,
    CompressionFailed = tinyexr.EXR_ERROR_COMPRESSION_FAILED,
    Io = tinyexr.EXR_ERROR_IO,
    BufferTooSmall = tinyexr.EXR_ERROR_BUFFER_TOO_SMALL,
    Timeout = tinyexr.EXR_ERROR_TIMEOUT,
    Cancelled = tinyexr.EXR_ERROR_CANCELLED,
    NotReady = tinyexr.EXR_ERROR_NOT_READY,
    MissingAttribute = tinyexr.EXR_ERROR_MISSING_ATTRIBUTE,
    FetchFailed = tinyexr.EXR_ERROR_FETCH_FAILED,
    OutOfBounds = tinyexr.EXR_ERROR_OUT_OF_BOUNDS,
    AlreadyInitialized = tinyexr.EXR_ERROR_ALREADY_INITIALIZED,
    NotInitialized = tinyexr.EXR_ERROR_NOT_INITIALIZED,
    InvalidState = tinyexr.EXR_ERROR_INVALID_STATE,
};

/// Returns whether the EXR result is a success
/// The logic is taken from the tinyexr library instead of using the C macro.
pub fn succeeded(result: Result) bool {
    return @intFromEnum(result) >= 0;
}

/// Returns whether the EXR result is an error.
/// The logic is taken from the tinyexr library instead of using the C macro.
pub fn failed(result: Result) bool {
    return @intFromEnum(result) < 0;
}

pub const ExrError = error{
    InvalidHandle,
    InvalidArgument,
    OutOfMemory,
    InvalidMagic,
    InvalidVersion,
    InvalidData,
    UnsupportedFormat,
    UnsupportedCompression,
    DecompressionFailed,
    CompressionFailed,
    Io,
    BufferTooSmall,
    Timeout,
    Cancelled,
    NotReady,
    MissingAttribute,
    FetchFailed,
    OutOfBounds,
    AlreadyInitialized,
    NotInitialized,
    InvalidState,
};

fn resultToError(res: Result) ExrError {
    return switch (res) {
        Result.Success, Result.Incomplete, Result.WouldBlock, Result.Suspended => @panic("expected error result"),
        inline else => |tag| @field(ExrError, @tagName(tag)),
    };
}

pub const DataSource = struct {
    c: tinyexr.ExrDataSource,
    mapped_data: ?[]align(std.heap.page_size_min) const u8,

    pub const FromFileError = std.fs.File.OpenError || std.fs.File.GetEndPosError || std.posix.MMapError || ExrError;

    pub fn fromMemory(data: []const u8) ExrError!DataSource {
        var ds: tinyexr.ExrDataSource = undefined;
        const dataSourceResult: Result = @enumFromInt(tinyexr.exr_data_source_from_memory(@ptrCast(data.ptr), data.len, &ds));

        if (failed(dataSourceResult)) {
            return resultToError(dataSourceResult);
        }

        return .{
            .c = ds,
            .mapped_data = null,
        };
    }

    pub fn fromFile(path: []const u8) FromFileError!DataSource {
        const file = try std.fs.cwd().openFile(std.mem.sliceTo(path, 0), .{});
        defer file.close();

        const file_size = try file.getEndPos();
        const mapped = try std.posix.mmap(null, file_size, std.posix.PROT.READ, .{ .TYPE = .SHARED }, file.handle, 0);

        var ds: tinyexr.ExrDataSource = undefined;
        const dataSourceResult: Result = @enumFromInt(tinyexr.exr_data_source_from_memory(@ptrCast(mapped.ptr), mapped.len, &ds));

        if (failed(dataSourceResult)) {
            std.posix.munmap(mapped);
            return resultToError(dataSourceResult);
        }

        return .{
            .c = ds,
            .mapped_data = mapped,
        };
    }

    pub fn deinit(self: DataSource) void {
        if (self.mapped_data) |mapped| {
            std.posix.munmap(mapped);
        }
    }
};

fn error_callback(_: ?*anyopaque, _: [*c]const tinyexr.ExrErrorInfo) callconv(.c) void {
    //_: Result = @enumFromInt(err.*.code);
}

pub const Context = struct {
    c: tinyexr.ExrContext,
    create_info: tinyexr.ExrContextCreateInfo,

    pub fn create() ExrError!Context {
        var ctx: tinyexr.ExrContext = undefined;
        const info = tinyexr.ExrContextCreateInfo{
            .error_callback = error_callback,
            .api_version = Version.apiVersion,
        };

        const ctxResult: Result = @enumFromInt(tinyexr.exr_context_create(&info, &ctx));
        if (failed(ctxResult)) {
            return resultToError(ctxResult);
        }

        return .{
            .c = ctx,
            .create_info = info,
        };
    }

    pub fn deinit(self: Context) void {
        tinyexr.exr_context_destroy(self.c);
    }
};

pub const Image = struct {
    c: tinyexr.ExrImage,
};

pub const Decoder = struct {
    c: tinyexr.ExrDecoder,

    pub fn create(ctx: Context, source: DataSource) ExrError!Decoder {
        var decoder: tinyexr.ExrDecoder = undefined;

        const info = tinyexr.ExrDecoderCreateInfo{
            .source = source.c,
        };

        const decResult: Result = @enumFromInt(tinyexr.exr_decoder_create(ctx.c, &info, &decoder));
        if (failed(decResult)) {
            return resultToError(decResult);
        }

        return .{
            .c = decoder,
        };
    }

    pub fn parseHeader(self: Decoder) ExrError!Image {
        var image: tinyexr.ExrImage = undefined;

        const imageResult: Result = @enumFromInt(tinyexr.exr_decoder_parse_header(self.c, &image));
        if (failed(imageResult)) {
            return resultToError(imageResult);
        }

        return .{
            .c = image,
        };
    }

    pub fn deinit(self: Decoder) void {
        tinyexr.exr_decoder_destroy(self.c);
    }
};

test "exr magic" {
    const ds = try DataSource.fromMemory(&.{ 0x76, 0x2F, 0x31, 0x01 });
    defer ds.deinit();
}

test "errors" {
    try testing.expectEqual(ExrError.Io, resultToError(Result.Io));
}

test "context" {
    const ctx = try Context.create();
    defer ctx.deinit();
}

test "fromFile - file not found" {
    const result = DataSource.fromFile("nonexistent_file.exr");
    try testing.expectError(error.FileNotFound, result);
}

test "decoder" {
    const ctx = try Context.create();
    defer ctx.deinit();

    const ds = try DataSource.fromMemory(&.{ 0x76, 0x2F, 0x31, 0x01, 0x03, 0x00, 0x00, 0x00 });
    defer ds.deinit();

    const dec = try Decoder.create(ctx, ds);
    defer dec.deinit();

    const image = dec.parseHeader();
    try testing.expectError(ExrError.InvalidVersion, image);
}
