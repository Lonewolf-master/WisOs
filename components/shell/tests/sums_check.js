// Works out each text given as JSON with the rules of the calculator and the real engine, four at a time.
const fs = require("fs"), vm = require("vm"), { execFile } = require("child_process");
const box = vm.createContext({});
vm.runInContext(fs.readFileSync(process.argv[2], "utf8").replace(".pragma library", "") + ";this.api={prepare,result}", box);
const texts = JSON.parse(process.argv[3]), answers = [];

function next(place) {
    if (place >= texts.length)
        return Promise.resolve();
    const { trouble, words, money } = box.api.prepare(texts[place]);
    const done = trouble ? Promise.resolve({ trouble }) : new Promise(tell => execFile(words[0], words.slice(1), { timeout: 5000 }, (error, said) => {
        const result = box.api.result(said, !error);
        tell(result ? { result, money } : { trouble: "words" });
    }));
    return done.then(answer => {
        answers[place] = answer;
        return next(place + 4);
    });
}

Promise.all([0, 1, 2, 3].map(next)).then(() => console.log(JSON.stringify(answers)));
