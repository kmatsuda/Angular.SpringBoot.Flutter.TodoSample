import { HttpErrorResponse } from '@angular/common/http';

/** API のエラー応答（{"errors": [...]}）を画面表示用の文字列にする */
export function toErrorMessage(err: HttpErrorResponse): string {
  if (err.status === 0) {
    return 'バックエンドに接続できません。Spring Boot (localhost:8080) が起動しているか確認してください。';
  }
  if (Array.isArray(err.error?.errors)) {
    return (err.error.errors as string[]).join(' / ');
  }
  if (err.status === 403) {
    return '操作が拒否されました。画面を再読み込みしてからもう一度お試しください。';
  }
  return `エラーが発生しました (${err.status})`;
}
