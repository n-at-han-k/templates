{
  desription = "templates";

  outputs = { self }: {
    templates = {
      ruby-ffi = {
        path = "./ruby-ffi";
        description = "ruby-ffi"
      };
    };
  };
}
