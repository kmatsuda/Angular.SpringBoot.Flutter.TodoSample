import { Component, OnInit, inject, input, signal } from '@angular/core';
import { HttpErrorResponse } from '@angular/common/http';
import { FormBuilder, ReactiveFormsModule } from '@angular/forms';
import { Router, RouterLink } from '@angular/router';
import { AuthService } from '../../auth/auth.service';
import { toErrorMessage } from '../../shared/http-error';
import { PASSWORD_HINT, passwordValidators, sameValue } from '../../shared/password';

/** パスワード再設定メールの URL から開く画面（新しいパスワードを 2 回入力 → 完了後 TODO 画面へ） */
@Component({
  selector: 'app-reset-password-page',
  imports: [ReactiveFormsModule, RouterLink],
  templateUrl: './reset-password-page.html',
})
export class ResetPasswordPage implements OnInit {
  private readonly auth = inject(AuthService);
  private readonly router = inject(Router);
  private readonly fb = inject(FormBuilder);

  /** クエリパラメーター: メールに書かれたトークン */
  readonly token = input<string>();

  protected readonly hint = PASSWORD_HINT;
  protected readonly state = signal<'checking' | 'ready' | 'invalid'>('checking');
  protected readonly email = signal('');
  protected readonly errorMessage = signal<string | null>(null);
  protected readonly submitting = signal(false);

  protected readonly form = this.fb.nonNullable.group(
    {
      password: ['', passwordValidators],
      passwordConfirm: ['', passwordValidators.slice(0, 1)],
    },
    { validators: sameValue('password', 'passwordConfirm') },
  );

  ngOnInit(): void {
    const token = this.token();
    if (!token) {
      this.invalid('URL が正しくありません。メールに記載の URL をそのまま開いてください。');
      return;
    }
    this.auth.checkPasswordReset(token).subscribe({
      next: ({ email }) => {
        this.email.set(email);
        this.state.set('ready');
      },
      error: (err: HttpErrorResponse) => this.invalid(toErrorMessage(err)),
    });
  }

  protected submit(): void {
    if (this.form.invalid) {
      this.form.markAllAsTouched();
      return;
    }
    const { password, passwordConfirm } = this.form.getRawValue();
    this.submitting.set(true);
    this.errorMessage.set(null);
    this.auth.resetPassword(this.token()!, password, passwordConfirm).subscribe({
      next: () => this.router.navigate(['/todos']),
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
