# Security Policy / セキュリティポリシー

NIARIM（手描きアニメーション制作アプリ）および関連サービスの脆弱性報告を受け付けます。
We welcome reports of security vulnerabilities in NIARIM and its related services.

## Reporting a vulnerability / 脆弱性の報告方法

**公開Issueには書かないでください。** 次のいずれかで非公開に報告してください。

1. GitHub Private Vulnerability Reporting（推奨）:
   <https://github.com/sakurasemaika-creator/NIARIM/security/advisories/new>
2. 上記が利用できない場合: `support@miranima-studio.com` 宛にメール
   （件名に `[security]` と付けてください）

Please do **not** open a public issue. Use GitHub Private Vulnerability
Reporting (link above), or email `support@miranima-studio.com` with
`[security]` in the subject line if that is unavailable.

報告には、再現手順、影響を受けるバージョン／画面／URL、想定される影響を
含めてください。実在のユーザーデータにはアクセスしないでください。

Please include reproduction steps, the affected version / screen / URL, and
the expected impact. Do not access real user data.

## Scope / 対象範囲

- NIARIM アプリ（Android / Windows）
- NIARIM Web サイト（<https://niarim.miranima-studio.com>）
- NIARIM バックエンド API（作品広場・課金検証・特典交換など）

対象外: 第三者サービス自体（Google / YouTube / Firebase / Cloudflare / AWS 等）
の脆弱性、ソーシャルエンジニアリング、物理的攻撃、サービス拒否（DoS）を
目的とする負荷試験、スパムやコンテンツモデレーションに関する通常の通報
（アプリ内通報機能をご利用ください）。

Out of scope: vulnerabilities in third-party services themselves, social
engineering, physical attacks, denial-of-service load testing, and ordinary
spam / content-moderation reports (please use the in-app report feature).

## Response targets / 受付・対応の目安

個人開発のため、次を目安とします（保証ではありません）。

- 受付確認: 7日以内
- 初期評価（再現確認・深刻度判定）: 14日以内
- 修正方針の連絡: 評価後、深刻度に応じて随時

修正が公開されるまでは、詳細の公開をお控えください（協調的開示）。
原則として報告から90日以内の修正・公開を目指します。

As a solo-developed project, we aim to acknowledge reports within 7 days
and complete initial triage within 14 days. Please keep details private
until a fix is released (coordinated disclosure); we aim to fix and
disclose within 90 days of the report.

## Safe harbor / セーフハーバー

本ポリシーに従い、善意で、対象範囲内で行われた調査については、
法的措置を取ることはありません。次の条件を守ってください。

- 自分のアカウント・自分のデータの範囲で検証すること
- 他のユーザーのデータへアクセス・改変・削除しないこと
- サービスの可用性を損なう行為（DoS、大量リクエスト等）をしないこと
- 見つけた情報を、修正公開前に第三者へ開示しないこと

We will not pursue legal action for good-faith research conducted within
this policy and scope, provided you only test with your own account and
data, do not access or modify other users' data, do not degrade service
availability, and do not disclose findings before a fix is released.

## Rewards / 報奨金

報奨金（バグバウンティ）は提供していません。ご報告への謝意として、
希望される場合は修正公開時のクレジット掲載で対応します。

We do not offer monetary rewards. With your permission, we are happy to
credit you when the fix is disclosed.
