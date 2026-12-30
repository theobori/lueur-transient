{
  lib,
  melpaBuild,
}:
melpaBuild {
  pname = "lueur-transient";
  version = "1.0.0";

  src = ./.;

  meta = {
    homepage = "https://github.com/theobori/lueur-transient";
    description = "A Transient interface for lueur";
    license = lib.licenses.gpl3Plus;
    maintainers = with lib.maintainers; [ theobori ];
  };
}
