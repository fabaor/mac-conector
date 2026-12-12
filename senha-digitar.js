ObjC.import("Foundation");

function run(argv) {
  var enter = argv.length > 0 && argv[0] === "1";
  var stdin = $.NSFileHandle.fileHandleWithStandardInput;
  var data = stdin.readDataToEndOfFile;
  var str = $.NSString.alloc.initWithDataEncoding(data, $.NSUTF8StringEncoding).js;
  if (str === undefined || str === null) {
    return "Nao consegui ler a senha do Chaveiro.";
  }
  str = str.replace(/[\r\n]+$/, "");
  var se = Application("System Events");
  se.keystroke(str);
  if (enter) {
    se.keyCode(36);
  }
  return "Digitei a senha no campo da frente.";
}
