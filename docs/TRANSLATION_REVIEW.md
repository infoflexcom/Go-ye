# Translation review

Strings added in Slice 3 (leader edit, reassign, member edit, notifications inbox). Each row is a key in `apps/mobile_desktop/lib/common/language.dart`.

**Status: not yet reviewed by a native speaker.** The Yoruba, Hausa, Igbo, and Nigerian Pidgin text was written by the development team, not by a translator. Before the pilot, a native speaker for each language should check every row and record the result in the last column. Until then, treat these strings as draft.

Review rule: a string is accepted only when the reviewer confirms the meaning is right for a church leader or follow-up worker reading it on a phone, and the tone is not harsher than the English.

| Key | en | yo | ha | ig | fr | pcm | Reviewed by / date |
|---|---|---|---|---|---|---|---|
| `editDecisionTitle` | Edit decision | Ṣe àtúnṣe ìpinnu | Gyara shawara | Dezie mkpebi | Modifier la décision | Edit di decision | _pending_ |
| `stageNotesOnly` | You can change the stage and the notes. The other details are read-only for you. | O lè yí ìpele àti àkíyèsí padà. Àwọn ìsọfúnni yòókù jẹ́ ka nìkan fún ọ. | Kana iya canza mataki da bayanin kula kawai. Sauran bayanai ba za ka iya canza su ba. | Ị nwere ike ịgbanwe ọkwa na ndetu naanị. Ozi ndị ọzọ bụ naanị ịgụ maka gị. | Vous pouvez modifier l’étape et les notes. Les autres informations sont en lecture seule pour vous. | You fit change di stage and di notes only. Di oda details na read-only for you. | _pending_ |
| `fieldName` | Full name | Orúkọ kíkún | Cikakken suna | Aha zuru oke | Nom complet | Full name | _pending_ |
| `fieldStage` | Stage | Ìpele | Mataki | Ọkwa | Étape | Stage | _pending_ |
| `fieldStatus` | Status | Ipò | Matsayi | Ọnọdụ | Statut | Status | _pending_ |
| `statusActive` | Active | Ń ṣiṣẹ́ | Mai aiki | Na-arụ ọrụ | Actif | Active | _pending_ |
| `statusInactive` | Inactive | Kò ṣiṣẹ́ | Ba ya aiki | Anaghị arụ ọrụ | Inactif | Inactive | _pending_ |
| `fieldNotes` | Notes | Àkíyèsí | Bayanin kula | Ndetu | Notes | Notes | _pending_ |
| `refusedOutOfScope` | This change was refused. This person or parish is outside your area, so it was not saved. | A kọ àtúnṣe yìí. Ènìyàn tàbí ìjọ yìí kò sí nínú agbègbè rẹ, nítorí náà a kò fi pamọ́. | An ƙi wannan canjin. Wannan mutum ko cocin ba suna cikin yankinka ba, don haka ba a adana shi ba. | A jụrụ mgbanwe a. Onye a ma ọ bụ parish a adịghị n’ime mpaghara gị, ya mere ejighị ya chekwa. | Cette modification a été refusée. Cette personne ou cette paroisse est hors de votre périmètre, elle n’a donc pas été enregistrée. | Dem no accept dis change. Di person or parish no dey under your area, so e no save. | _pending_ |
| `refusedGone` | This record no longer exists, so the change could not be saved. | Àkọsílẹ̀ yìí kò sí mọ́, nítorí náà a kò lè fipamọ́ àtúnṣe náà. | Wannan bayanin ba ya ƙara wanzuwa ba, don haka ba a iya adana canjin ba. | Ndekọ a adịghịzi, ya mere enweghị ike ichekwa mgbanwe a. | Cet enregistrement n’existe plus, la modification n’a donc pas pu être enregistrée. | Dis record no dey again, so we no fit save di change. | _pending_ |
| `refusedGeneric` | The change could not be saved. Please try again. | A kò lè fipamọ́ àtúnṣe náà. Jọ̀wọ́ gbìyànjú lẹ́ẹ̀kansi. | Ba a iya adana canjin ba. Don Allah a sake gwadawa. | Enweghị ike ichekwa mgbanwe a. Biko nwalee ọzọ. | La modification n’a pas pu être enregistrée. Veuillez réessayer. | We no fit save di change. Abeg try again. | _pending_ |
| `refusedTitle` | Not saved | Kò fipamọ́ | Ba a adana ba | Ejighị ya chekwa | Non enregistré | Dem no save am | _pending_ |
| `dismissNotice` | Dismiss | Pa á rẹ́ | Rufe | Hichapụ | Ignorer | Dismiss | _pending_ |
| `reassignNothingChanged` | Choose a different parish or worker to reassign. | Yan ẹ̀ka tàbí òṣìṣẹ́ mìíràn láti tún yàn. | Zaɓi wata coci ko wani ma’aikaci don sake sanyawa. | Họrọ parish ma ọ bụ onye ọrụ ọzọ iji nye ya ọzọ. | Choisissez une autre paroisse ou un autre responsable pour réattribuer. | Pick different parish or worker to reassign am. | _pending_ |
| `reassignConfirmTitle` | Reassign this decision? | Ṣé o fẹ́ tún ìpinnu yìí yàn? | Shin kana son sake sanya wannan shawara? | Ị chọrọ ịnye mkpebi a ọzọ? | Réattribuer cette décision ? | You sure say you want reassign dis decision? | _pending_ |
| `reassignConfirmBody` | Open follow-up tasks move to the new worker, and the new worker and the receiving pastor are notified. | Àwọn iṣẹ́ ìtẹ̀lé tí kò tí ì parí yóò lọ sí òṣìṣẹ́ tuntun, a ó sì sọ fún òun àti olùṣọ́-àgùntàn ẹ̀ka tuntun. | Ayyukan bibiya da ba a gama ba za su koma ga sabon ma’aikaci, kuma za a sanar da shi da fasto na cocin da za a mika wa. | Ọrụ nlekọta ndị emeghị ga-aga onye ọrụ ọhụrụ, a ga-agwa onye ahụ na onye ụkọchukwu parish ahụ. | Les suivis encore ouverts passeront au nouveau responsable, qui et le pasteur de la paroisse d’accueil seront prévenus. | Di follow-up tasks wey never finish go move go di new worker, and di new worker and di pastor for di receiving parish go get notification. | _pending_ |
| `reassignConfirmAction` | Reassign | Tún yàn | Sake sanya | Nye ọzọ | Réattribuer | Reassign | _pending_ |
| `reassignTitle` | Reassign decision | Tún ìpinnu yàn | Sake sanya shawara | Nye mkpebi ọzọ | Réattribuer la décision | Reassign decision | _pending_ |
| `reassignParish` | Receiving parish | Ẹ̀ka tí ń gbà | Cocin da za a mika wa | Parish na-anata | Paroisse d’accueil | Receiving parish | _pending_ |
| `reassignWorker` | Follow-up worker | Òṣìṣẹ́ ìtẹ̀lé | Ma’aikacin bibiya | Onye ọrụ nlekọta | Responsable du suivi | Follow-up worker | _pending_ |
| `reassignContinue` | Continue | Tẹ̀síwájú | Ci gaba | Gaa n’ihu | Continuer | Continue | _pending_ |
| `savedOnPhone` | Saved on this phone. It will reach the server when you are online. | A fipamọ́ sórí fóònù yìí. Yóò dé orí ẹ̀rọ nígbà tí o bá wà lórí ayélujára. | An adana a wannan wayar. Zai isa uwar garke idan ka kasance kan layi. | Echekwara ya n’ekwentị a. Ọ ga-aba n’usoro mgbe ị nọ n’ịntanetị. | Enregistré sur ce téléphone. Il sera envoyé au serveur dès que vous serez en ligne. | E don save for dis phone. E go reach di server as soon as you online. | _pending_ |
| `changesSaved` | Changes saved. | A ti fipamọ́ àtúnṣe. | An adana canje-canje. | Echekwara mgbanwe. | Modifications enregistrées. | Change don save. | _pending_ |
| `reassignedDone` | Decision reassigned. The new worker has been notified. | A ti tún ìpinnu yàn. A ti sọ fún òṣìṣẹ́ tuntun. | An sake sanya shawarar. An sanar da sabon ma’aikaci. | Enyela mkpebi ọzọ. Agwala onye ọrụ ọhụrụ. | Décision réattribuée. Le nouveau responsable a été prévenu. | Decision don reassign. New worker don get notification. | _pending_ |
| `nothingChanged` | Nothing has changed. | Kò sí àyípadà kankan. | Babu abin da ya canza. | Ihe adịghị agbanwe. | Rien n’a changé. | Nothing don change. | _pending_ |
| `editDecision` | Edit | Ṣàtúnṣe | Gyara | Dezie | Modifier | Edit | _pending_ |
| `reassignDecision` | Reassign | Tún yàn | Sake sanya | Nye ọzọ | Réattribuer | Reassign | _pending_ |
| `notificationsTitle` | Notifications | Àwọn ìfitónilétí | Sanarwa | Ozi | Notifications | Notifications | _pending_ |
| `notificationsEmpty` | Nothing new for you. | Kò sí ohun tuntun fún ọ. | Babu wani sabon abu a gare ka. | Enweghị ihe ọhụrụ maka gị. | Rien de nouveau pour vous. | Nothing new for you. | _pending_ |
| `notificationsLoadError` | Could not load notifications. Pull down to try again. | A kò lè ka àwọn ìfitónilétí. Fa sísàlẹ̀ láti gbìyànjú lẹ́ẹ̀kansi. | Ba a iya loda sanarwa ba. Ja ƙasa don sake gwadawa. | Enweghị ike ibudata ozi. Dọpụ ala ka ịnwalee ọzọ. | Impossible de charger les notifications. Tirez vers le bas pour réessayer. | We no fit load notifications. Pull down try again. | _pending_ |
| `notifReassignedToYou` | A decision was reassigned to you | A fi ìpinnu kan lé ọ lọ́wọ́ | An mika maka ku shawara | Enyela gị mkpebi | Une décision vous a été attribuée | Dem assign one decision to you | _pending_ |
| `notifReassignedToParish` | A decision was sent to your parish | A fi ìpinnu ránṣẹ́ sí ẹ̀ka rẹ | An aika shawara zuwa cocin ku | Ezipụla mkpebi na parish gị | Une décision a été envoyée à votre paroisse | Dem send one decision to your parish | _pending_ |
| `notifOther` | New notification | Ìfitónilétí tuntun | Sabuwar sanarwa | Ozi ọhụrụ | Nouvelle notification | New notification | _pending_ |
| `markRead` | Mark as read | Samisí pé a ti kà | Alamar an karanta | Kpọọ ka agụrụ | Marquer comme lu | Mark as read | _pending_ |
| `openDecision` | Open decision | Ṣí ìpinnu | Buɗe shawara | Mepee mkpebi | Ouvrir la décision | Open decision | _pending_ |
| `editMemberTitle` | Edit member | Ṣàtúnṣe ọmọ ìjọ | Gyara memba | Dezie onye otu | Modifier le membre | Edit member | _pending_ |

Strings that already existed and were reused (not new, so not listed above): `phone`, `address`, `language`, `saveChanges`, `cancel`, `readOnlyOtherUnit`, `journey`.

| `signOutBlocked` | Sign-out needs a connection first, so this phone can stop receiving your notifications. Connect and try again. | Láti jáde, o nílò asopọ̀ ayélujára kí fóònù yìí lè dáwọ́ ìfitónilétí rẹ dúró. Sopọ̀ kí o sì tún gbìyànjú. | Fita yana buƙatar haɗin intanet, don wayar nan ta daina karɓar sanarwarku tukuna. Haɗa ka sake gwadawa. | Ịpụ na-achọ njikọ ịntanetị, ka ekwentị a wee kwụsị ịnata ozi gị. Jikọọ ma nwalee ọzọ. | La déconnexion nécessite une connexion, pour que ce téléphone cesse de recevoir vos notifications. Connectez-vous et réessayez. | Sign out need internet first, so dis phone fit stop to dey get your notifications. Connect and try again. | _pending_ |
