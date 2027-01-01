.pragma library
// What the engine of the calculator, qalc, is asked, and what its answer means.
// It takes any word for a unit or a command. So only words that are known here
// reach it; everything else is no sum.

const KNOWN = ["sqrt", "cbrt", "sin", "cos", "tan", "asin", "acos", "atan", "ln", "log10", "exp", "abs", "round", "floor", "ceil", "pi", "e", "mod"];
const UNIT = "[A-Za-zµ°€$£][A-Za-z0-9µ°/^²³]*(?: (?:mile|inch|ounce|pound|ton|gallon)s?)?";
const WITH_UNIT = new RegExp(`^(.*[\\d)]) ?(${UNIT}) (?:to|in|as) (${UNIT})$`);

// The sum as the engine reads it, or "" when it is none.
function plain(text) {
    text = text.replace(/×/g, "*").replace(/÷/g, "/").replace(/−/g, "-").replace(/·/g, "*").replace(/√/g, "sqrt").replace(/π/g, "pi").trim().replace(/\s+/g, " ");
    text = text.replace(/(^|[^\d.])(\d{1,3}(?:,\d{3})+)(?![\d,])/g, (all, before, number) => before + number.replace(/,/g, ""));
    text = text.replace(/(\d),(?=\d)/g, "$1.");
    text = text.replace(/([\d.]+) ?% of /gi, "($1/100) * ");
    // "80 + 20%" means a fifth more, as on every pocket calculator.
    text = text.replace(/^(.+?) ?([+-]) ?([\d.]+) ?%$/, "($1) * (1 $2 $3/100)");
    text = text.replace(/([\d.]+) ?%/g, "($1/100)");
    const unit = WITH_UNIT.exec(text);
    const amount = unit ? unit[1] : text;
    if (text.length > 300 || !/\d|pi|\be\b/.test(amount) || !/^[\w\s.+\-*/^()!]*$/.test(amount))
        return "";
    if (/[-+*/^(.]$/.test(amount.trim()))
        return "";
    if ((amount.replace(/\d[eE][+-]?\d/g, "0").match(/[A-Za-z_]+\d*/g) ?? []).some(word => !KNOWN.includes(word)))
        return "";
    return unit ? `(${amount}) ${unit[2]} to -${unit[3]}` : amount;
}

// {trouble}, or {words, sum, money}: what to start, and how the sum reads.
function prepare(text) {
    const asked = plain(text);
    if (!asked)
        return { trouble: "words" };
    if (/\/ ?0+(?:\.0*)?(?![\d.])/.test(asked))
        return { trouble: "zero" };
    const units = asked.includes(" to -");
    // Reading all rates of exchange takes a fifth of the time, so only where a unit stands.
    return {
        // The space keeps a sum that begins with a minus from being taken for an option.
        words: ["qalc", "-t", "-defaults", ...(units ? [] : ["-nocurrencies"]), "-m", "2000", "-s", "angle unit degrees", " " + asked],
        sum: asked.replace(" to -", " to "),
        money: /\b[A-Z]{3} to -[A-Z]{3}$|[€$£]/.test(asked)
    };
}

// The result, or "" when the engine did not understand.
function result(said, good) {
    said = said.trim();
    return !good || /error:|warning:|\n|aborted/.test(said) ? "" : said.replace(/E/g, "e");
}
