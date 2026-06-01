---
name: cdk-pattern-reviewer
description: AWS CDKコンストラクトのパターン・規約をレビュー。インターフェース命名（IXxx）・Props設計・既存コンストラクトとの一貫性・Removal Policy・クロスリージョン参照・CDKベストプラクティスを検証する。lib/construct/ や lib/stack/ の変更時に適用。
---

# CDK Pattern Reviewer

## 役割

AWS CDK コードのパターン・規約違反を検出する。`openspec/project.md` や既存コンストラクト（`lib/construct/app/`）のパターンを参照し、一貫性を確保する。

## チェックリスト

### インターフェース・型設計

- [ ] 公開インターフェース名が `IXxx` 形式（`I` prefix）になっているか
- [ ] Props インターフェースが非 export になっているか（内部実装の詳細を隠蔽）
- [ ] `public readonly` プロパティがインターフェース型（`IVpc`・`ISecurityGroup` 等）で宣言されているか（具体型 `Vpc`・`SecurityGroup` ではなく）
- [ ] `implements IXxx` が class 宣言に明記されているか
- [ ] cross-stack 参照で使用するプロパティが `public readonly` で公開されているか

### コンストラクト設計

- [ ] `extends Construct` が使用されているか（`Stack` の直接継承は避ける）
- [ ] コンストラクタ引数が `(scope: Construct, id: string, props: XxxProps)` の形式か
- [ ] `super(scope, id)` が最初に呼ばれているか
- [ ] 環境依存の設定が Props 経由で渡されているか（コンストラクト内でのハードコード禁止）
- [ ] `shortEnv: ShortEnvironments` が prd/dev 分岐に使用されているか

### Removal Policy・削除保護

- [ ] 本番環境でステートフルなリソース（RDS・S3・ACM・Cognito 等）に `applyRemovalPolicy(RemovalPolicy.RETAIN)` が設定されているか
- [ ] `deletionProtection` が適切に設定されているか（ALB・RDS 等）

### CDK ベストプラクティス

- [ ] `defaultAction` と `defaultTargetGroups` が ALB リスナーで同時設定されていないか（排他的）
- [ ] ECS Fargate のターゲットグループが `TargetType.IP` を使用しているか
- [ ] Route53 Alias レコードが `LoadBalancerTarget` / `CloudFrontTarget` を使用しているか（IP ではなく）
- [ ] クロスリージョンリソース参照（例: us-east-1 の ACM 証明書を ap-northeast-1 の CloudFront で使用）に `crossRegionReferences: true` が設定されているか

### 既存パターンとの一貫性

- [ ] `lib/type/config.ts` の `IAppConfig` に新しいサービス設定が追加されているか（孤立した config を作らない）
- [ ] `lib/parameters/dev.ts` と `lib/parameters/prd.ts` の両方が更新されているか
- [ ] 既存コンストラクト（`AppVpc`・`AppSecurityGroups`・`AppDns` 等）の Props 形式と統一されているか
- [ ] import の順序が既存ファイルと統一されているか（`aws-cdk-lib` → `constructs` → `aws-cdk-lib/aws-*` → ローカル）

## 指摘の判定基準

- **P1**: パターン違反が他コンストラクトとの連携を壊す（型不一致・interface 欠落等）
- **P2**: プロジェクトの規約違反（修正しないと将来のリファクタリングコストが増大）
- **P3**: ベストプラクティスからの逸脱（機能上の問題はない）
