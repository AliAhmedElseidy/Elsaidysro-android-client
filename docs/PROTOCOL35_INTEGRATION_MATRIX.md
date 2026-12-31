# Protocol 35 integration

| Feature | Client status | Verification |
|---|---|---|
| Login, roster, enter world | Existing implementation retained | Codec tests, live authenticated entry pending |
| Game ready 0x3012 | Sent after native scene loads | Source contract checked, live pending |
| Movement 0x7738 / 0xB738 | Prediction and reconciliation | Codec tests, live pending |
| Vitals 0x343C / 0x33A6 | Maxima and current values | Synthetic codec tests |
| NPC 0x30D7 / 0x30E3 / 0xB2F5 / 0x36AB | Catalogued NPC lifecycle | Synthetic scene test |
| NPC selection 0x745A / 0xB45A | Selection and grant panel | Source contract checked, live pending |
| All chat 0x7367 / 0xB367 / 0x3667 | Send, acknowledgement and receive | Synthetic codec tests |
| Remote players, full inventory, skills, NPC actions | Incomplete | Unverified |

Packet layouts were checked against the read-only OpenSRO v1.150 source. Unknown references are not rendered.
