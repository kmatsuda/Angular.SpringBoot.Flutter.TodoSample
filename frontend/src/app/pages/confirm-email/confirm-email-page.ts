import { Component, OnInit, inject, input, signal } from '@angular/core';
import { HttpErrorResponse } from '@angular/common/http';
import { RouterLink } from '@angular/router';
import { AuthService } from '../../auth/auth.service';
import { toErrorMessage } from '../../shared/http-error';

/**
 * メールアドレス変更の確認（メールの URL から開く）。
 * メールのリンクを自動で開くセキュリティ製品などで勝手に確定しないよう、ボタンを押して確定する。
 */
@Component({
  selector: 'app-confirm-email-page',
  imports: [RouterLink],
  templateUrl: './confirm-email-page.html',
})
export class ConfirmEmailPage implements OnInit {
  private readonly auth = inject(AuthService);

  /** クエリパラメーター: メールに書かれたトークン */
  readonly token = input<string>();

  protected readonly state = signal<'checking' | 'ready' | 'done' | 'invalid'>('checking');
  protected readonly newEmail = signal('');
  protected readonly errorMessage = signal<string | null>(null);
  protected readonly submitting = signal(false);
  protected readonly signedIn = this.auth.user;

  ngOnInit(): void {
    const token = this.token();
    if (!token) {
      this.invalid('URL が正しくありません。メールに記載の URL をそのまま開いてください。');
      return;
    }
    this.auth.loadCurrentUser().subscribe();
    this.auth.checkEmailChange(token).subscribe({
      next: ({ email }) => {
        this.newEmail.set(email);
        this.state.set('ready');
      },
      error: (err: HttpErrorResponse) => this.invalid(toErrorMessage(err)),
    });
  }

  protected confirm(): void {
    this.submitting.set(true);
    this.errorMessage.set(null);
    this.auth.confirmEmailChange(this.token()!).subscribe({
      next: () => this.state.set('done'),
      error: (err: HttpErrorResponse) => {
        this.submitting.set(false);
        this.errorMessage.set(toErrorMessage(err));
      },
    });
  }

  private invalid(message: string): void {
    this.state.set('invalid');
    this.errorMessage.set(message);
  }
}
