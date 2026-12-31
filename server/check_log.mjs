// Gives the answers in a log of the self-test to SimpleWebAuthn, as the server would: node check_log.mjs <log> ...
import fs from 'node:fs';
import { verifyRegistrationResponse, verifyAuthenticationResponse } from '@simplewebauthn/server';

let bad = 0;
for (const file of process.argv.slice(2)) {
    let key, good = 0;
    for (const m of fs.readFileSync(file, 'utf8').matchAll(/ANSWER (\{.*\})/g)) {
        const { kind, challenge, answer } = JSON.parse(m[1]);
        const about = { response: answer, expectedChallenge: challenge, expectedOrigin: 'https://example.com', expectedRPID: 'example.com' };
        try {
            if (kind === 'create') {
                const r = await verifyRegistrationResponse(about);
                key = r.registrationInfo.credential;
                r.verified ? good++ : bad++;
            } else (await verifyAuthenticationResponse({ ...about, credential: key })).verified ? good++ : bad++;
        } catch (e) { bad++; console.log(file, e.message); }
    }
    console.log(`${file}: ${good} answers are right`);
    if (good < 3) bad++;
}
process.exit(bad ? 1 : 0);
