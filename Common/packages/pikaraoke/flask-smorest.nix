{
  lib,
  buildPythonPackage,
  fetchPypi,
  flit-core,
  werkzeug,
  flask,
  marshmallow,
  webargs,
  apispec,
}:

# Not in nixpkgs (26.05) yet; PiKaraoke needs it for its REST API blueprints.
buildPythonPackage rec {
  pname = "flask-smorest";
  version = "0.46.2";
  pyproject = true;

  src = fetchPypi {
    pname = "flask_smorest";
    inherit version;
    hash = "sha256-fZCZo3pa3UFWcNaQSuAy7vwdK6JDLwYNfASMdPxlWoA=";
  };

  build-system = [ flit-core ];

  dependencies = [
    werkzeug
    flask
    marshmallow
    webargs
    apispec
  ]
  ++ apispec.optional-dependencies.marshmallow or [ ];

  pythonImportsCheck = [ "flask_smorest" ];

  meta = {
    description = "DB agnostic framework to build auto-documented REST APIs with Flask and marshmallow";
    homepage = "https://github.com/marshmallow-code/flask-smorest";
    license = lib.licenses.mit;
  };
}
