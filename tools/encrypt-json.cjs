#!/usr/bin/env node
/**
 * Encrypt a JSON file with a password so it can sit on a public static site.
 * AES-256-GCM, key from PBKDF2-SHA256 (600,000 rounds, random salt).
 * The admin page decrypts it in the browser with the same password.
 *
 * Usage: node tools/encrypt-json.cjs <in.json> <out.enc.json>
 * Password: $PHOTOS_ADMIN_PASSWORD, else ~/.config/ogarocious/photos-admin-password
 * Lives outside photos/ so it is never served.
 */
const fs = require("fs");
const os = require("os");
const path = require("path");
const crypto = require("crypto");

const [inFile, outFile] = process.argv.slice(2);
if (!inFile || !outFile) { console.error("usage: encrypt-json.cjs <in> <out>"); process.exit(2); }

let pw = process.env.PHOTOS_ADMIN_PASSWORD;
const pwFile = path.join(os.homedir(), ".config", "ogarocious", "photos-admin-password");
if (!pw && fs.existsSync(pwFile)) pw = fs.readFileSync(pwFile, "utf8").replace(/\r?\n$/, "");
if (!pw) { console.error("no admin password set (PHOTOS_ADMIN_PASSWORD or " + pwFile + ")"); process.exit(3); }

const iter = 600000;
const salt = crypto.randomBytes(16);
const iv = crypto.randomBytes(12);
const key = crypto.pbkdf2Sync(pw, salt, iter, 32, "sha256");
const cipher = crypto.createCipheriv("aes-256-gcm", key, iv);
const ct = Buffer.concat([cipher.update(fs.readFileSync(inFile)), cipher.final(), cipher.getAuthTag()]);
const b64 = (b) => b.toString("base64");
fs.writeFileSync(outFile, JSON.stringify({ v: 1, kdf: "PBKDF2-SHA256", iter, salt: b64(salt), iv: b64(iv), ct: b64(ct) }) + "\n");
