# Evidence preservation, disclosure, and reporting

This note describes evidence handling and published reporting routes. It does not conclude that a crime, a data-protection violation, intent, or damage occurred. A network request can be privacy-relevant without being unlawful.

## Preserve before changing

1. Keep the original system state if a legal review is plausible. Do not trigger another location request for decoration.
2. Record the date, time, UTC offset, clock synchronization state, package version, configuration, process arguments, and relevant logs.
3. Copy logs before rotation or vacuuming. Preserve the copied files read-only.
4. Hash each copied file with SHA-256. Record who copied it, when, from which system, and with which command.
5. Keep original wireless identifiers and coordinates private. Share them only through a controlled channel with a legitimate need.
6. Record every later redaction or export. A redacted file is a derivative, not the original.
7. Use a trusted timestamp or signed evidence manifest if a dispute about later modification matters. The unsigned hashes in this repository do not provide one.

The examined case has limitations. The network evidence is a text `strace` capture, not a full packet capture. It contains truncated buffers and no TLS session keys. The earliest apt transaction and early journals were already absent. The journal export was later redacted to remove an unrelated secret. The demo agent was hidden and stopped after the network observation, so the system was not preserved unchanged for a later legal seizure. Those facts must accompany any use of the record.

## What the evidence can support

The evidence supports statements about package state, D-Bus calls, process activity, scan timing, DNS, TCP, TLS parameters, record sizes, and the returned accuracy and description. Source code supports statements about request schema and program behavior.

The evidence does not reveal the old request plaintext, identify a person who read the data, prove retention on the server, or establish intent. It does not prove that the two earlier `InUse` journal intervals produced network traffic. A Qt state file corroborates one historical position result, not its transport or physical accuracy. The returned accuracy was 25,000 metres and the response used the `ipf` fallback.

The hospital network is a separate witness. Its resolver, DHCP, NAT, wireless-controller, association, and request logs are not in the laptop evidence. Their existence, retention, and ability to correlate the event are unknown. The visible remote recipient in the trace is BeaconDB. No hospital system is shown to have received the wireless list.

## Contact at ikb.at

The official ikb.at contact and imprint pages publish `kundenservice@ikb.at`. This is the best published email for technical assistance, but it is a general customer-service mailbox. No dedicated technical, IT, or security mailbox was found on the official pages checked.

The official privacy page publishes `datenschutz@ikb.at` for the data protection officer. Use that address for data-protection questions, not as an asserted security-incident channel.

- [Official contact page](https://www.ikb.at/kontakt)
- [Official imprint](https://www.ikb.at/impressum)
- [Official privacy page](https://www.ikb.at/datenschutz-cookies)
- [Official contact form](https://www.ikb.at/kundenservice/kontaktformular)

The pages also publish `0800 500 502` for customer service, `+43 512 502-5639` from outside Austria, and `0512 502 8000` for faults. Addresses and routes were checked on 2026-12-27. No message was sent and delivery was not tested.

## Incident and complaint routes in Austria

| Route | Published channel | Scope |
| --- | --- | --- |
| CERT.at | `reports@cert.at` | IT security incident reports. CERT.at says it is not a general IT helpdesk. |
| Austrian Data Protection Authority | `dsb@dsb.gv.at` or its online complaint form | Complaints by people who believe processing of their personal data violates data-protection law. |
| Criminal complaint | Any police station or a public prosecutor's office | A report of potentially criminal conduct. Filing does not establish an offence. |
| Bundeskriminalamt assessment | `against-cybercrime@bmi.gv.at` | A description for assessment. The office says this is not an official criminal complaint. |

Primary sources:

- [CERT.at incident reporting](https://www.cert.at/de/services/vorfall-melden)
- [CERT.at contact](https://www.cert.at/de/ueber-uns/kontakt)
- [Data Protection Authority complaint](https://dsb.gv.at/eingabe-an-die-dsb/beschwerde)
- [Data Protection Authority contact](https://dsb.gv.at/ueber-die-datenschutzbehoerde/kontakt)
- [Austrian government guidance on criminal complaints](https://www.oesterreich.gv.at/de/lexicon/S/Seite.991293)
- [Bundeskriminalamt reporting and preservation guidance](https://www.bundeskriminalamt.at/212/wie_erstatte_ich_anzeige/start.html)

The Bundeskriminalamt advises preserving messages and screenshots, changing no evidence, recording exact times, and bringing an affected device when possible. The Data Protection Authority distinguishes an affected person's complaint from a controller's own breach notification. Do not use the controller breach form as a personal complaint.

The Data Protection Authority pages were read through a public reader proxy because direct TLS retrieval failed in the research environment. Recheck the official pages before filing. The other sources were checked directly on 2026-12-27.

## Responsible disclosure

Give the recipient a short factual summary, the affected versions, the evidence limits, and a way to reproduce the check without sending location data. Do not publish BSSIDs, SSIDs, coordinates, account data, unrelated logs, or a person's identity. Do not test systems you do not own or lack permission to test. Do not demand a legal conclusion from a technical helpdesk.

The repository publishes detection tools and sanitized observations so other people can inspect their own computers. The original sensitive case artifacts remain private.
