const tinyexr = @import("tinyexr");

const test_options = @import("test_options");

test "read test image" {
    const ctx = try tinyexr.Context.create();
    defer ctx.deinit();

    const ds = try tinyexr.DataSource.fromFile(test_options.test_image_path ++ "/TestImages/SquaresSwirls.exr");
    defer ds.deinit();

    const decoder = try tinyexr.Decoder.create(ctx, ds);
    defer decoder.deinit();
}
