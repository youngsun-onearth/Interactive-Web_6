# 방명록 Supabase 재연결

2026-12-03, 현재 프로젝트에 방명록 테이블을 생성했습니다. 로컬 `.env.local`과 GitHub Actions의 두 연결 변수도 현재 프로젝트로 갱신하고 값 일치를 확인했습니다.

- 기존 GitHub Actions 변수의 프로젝트 `oahcdrypljincrzyyubz`는 DNS 조회에 실패했습니다.
- 로그인된 브라우저에서 확인한 현재 프로젝트는 **Unknown Reality Studio** (`eqkcasqukqnbkvrukbir`)입니다.
- 현재 프로젝트의 public 테이블 목록에는 `guestbook_entries`가 없었으며, 이번 작업에서 생성했습니다.
- 방명록 페이지와 메인 화면의 방명록 버튼은 구현되어 있습니다.
- 생성 전에는 REST API가 `PGRST205`(방명록 테이블 없음)를 반환했습니다. 생성 후에는 공개 키를 이용한 4개 열 조회와 Realtime INSERT 구독이 정상 동작했습니다. 키 값은 이 문서에 기록하지 않습니다.
- 검증 SQL의 테이블·열·RLS·조회·작성·작성 시각 보호·수정/삭제 차단·정책·Realtime 항목 10개가 모두 `true`였습니다.
- DB에서 `anon` 역할로 실제 INSERT와 작성 시각 자동 생성을 확인한 뒤 같은 트랜잭션을 롤백했습니다. REST 재조회로 임시 글이 남지 않았음을 확인했습니다.
- 현재 연결 값을 포함한 `npm run build`와 기존 방명록 테스트 5개가 통과했습니다. 기존 500KB 이상 청크 경고는 남아 있습니다.

## 완료한 연결 작업

로그인된 Chrome의 Supabase SQL Editor에서 생성 SQL과 검증 SQL을 직접 실행했습니다. 기존 Publishable key를 사용했으며, 새 자격 증명은 발급하지 않았습니다. 다른 서비스의 테이블은 변경하지 않았습니다.

로컬 개발 서버는 사용자가 직접 재시작해야 `.env.local` 변경을 읽습니다. GitHub 배포에는 저장소의 기존 `main` 코드를 사용하며, 로컬의 다른 미커밋 변경은 커밋하거나 푸시하지 않습니다.

새 연결 변수를 적용한 GitHub Pages 재배포의 build·deploy가 모두 성공했습니다: [Actions 실행 기록](https://github.com/youngsun-onearth/Interactive-Web_6/actions/runs/47055126890). 배포된 `guestbook.html`의 HTTP 200 응답과 JavaScript 번들에 현재 프로젝트 URL·공개 키가 반영된 것까지 확인했습니다. [배포 방명록 열기](https://youngsun-onearth.github.io/Interactive-Web_6/guestbook.html).

로컬의 방명록 버튼 활성화 등 미커밋 코드 변경은 이번 재배포에 포함하지 않았습니다. 배포된 메뉴에 버튼이 보이지 않으면 위 방명록 직접 주소를 사용할 수 있습니다.

## 직접 설정하는 경우

1. [현재 프로젝트 SQL Editor](https://supabase.com/dashboard/project/eqkcasqukqnbkvrukbir/sql/new)를 엽니다.
2. [`supabase/guestbook.sql`](../supabase/guestbook.sql) 전체를 실행합니다. 기존 프로젝트 안에 방명록 전용 테이블을 추가하므로 별도의 Supabase 프로젝트를 만들 필요가 없습니다. 다른 테이블은 변경하지 않습니다.
3. [`supabase/verify-guestbook.sql`](../supabase/verify-guestbook.sql) 전체를 실행합니다. 결과의 모든 항목이 `true`인지 확인합니다. 이 검증은 데이터를 변경하지 않습니다.
4. 현재 프로젝트의 **Connect** 또는 **Project Settings → API Keys**에서 Project URL과 기존 Publishable key를 확인합니다. Secret key와 service_role 키는 사용하지 않습니다.
5. 프로젝트 루트에 `.env.local`을 만들고 아래 두 값을 넣습니다. 키는 같은 프로젝트에서 복사한 실제 공개 키로 바꿉니다.

   ```dotenv
   VITE_SUPABASE_URL=https://eqkcasqukqnbkvrukbir.supabase.co
   VITE_SUPABASE_PUBLISHABLE_KEY=sb_publishable_실제공개키
   ```

6. [GitHub Actions Variables](https://github.com/youngsun-onearth/Interactive-Web_6/settings/variables/actions)의 같은 이름 두 변수도 현재 프로젝트 값으로 바꿉니다. `.env.local`은 GitHub에 업로드되지 않습니다.
7. 서버 없는 코드 검증은 `node --test tests/guestbook.test.mjs`와 `npm run build`로 수행합니다. 로컬 확인용 개발 서버는 사용자가 직접 실행하거나 재시작합니다.
8. 코드를 배포할 때에는 현재 작업 트리의 다른 미커밋 변경을 먼저 검토합니다. 배포 코드에 방명록 버튼 활성화가 포함되어 있는지 확인합니다. 코드가 이미 배포되어 있고 변수만 바꾼 경우에는 [Deploy to GitHub Pages](https://github.com/youngsun-onearth/Interactive-Web_6/actions/workflows/deploy.yml)에서 **Run workflow**로 다시 빌드·배포합니다.
9. 방명록에서 직접 테스트 글을 작성하고 새로고침 후 유지되는지 확인합니다. 다른 브라우저에서도 새 글이 자동 표시되는지 확인합니다.

## 생성되는 데이터베이스 구성

- 테이블: `public.guestbook_entries`
- 열: `id`(UUID), `name`(최대 30자), `message`(최대 500자), `created_at`(DB 자동 생성)
- 방문자: 공개 조회·작성 허용, 수정·삭제와 작성 시각 지정 금지
- RLS: 활성화, 조회·작성 정책 적용
- 실시간 알림: `supabase_realtime`에 이 테이블 추가

이전 프로젝트의 방명록 글은 새 테이블 생성만으로 복구되지 않습니다. 백업이 있다면 별도 복원 작업이 필요합니다.

참고: [Supabase API keys](https://supabase.com/docs/guides/getting-started/api-keys), [Postgres Changes](https://supabase.com/docs/guides/realtime/postgres-changes).
