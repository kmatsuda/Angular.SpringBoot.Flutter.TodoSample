import { Component, inject, signal } from '@angular/core';
import { HttpErrorResponse } from '@angular/common/http';
import { FormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { Router, RouterLink } from '@angular/router';
import { AuthService } from '../../auth/auth.service';
import { toErrorMessage } from '../../shared/http-error';
import { PASSWORD_HINT, passwordValidators, sameValue } from '../../shared/password';

/**
 * 新規ユーザー登録画面（2 段階）
 *
 * 1. メールアドレスを入力 → 6 桁の確認コードをメールで送信
 * 2. 確認コードとパスワード（2 回）を入力 → 登録完了・サインインして TODO 画面へ
 */
@Component({
  selector: 'app-signup-page',
  imports: [ReactiveFormsModule, RouterLink],
  templateUrl: './signup-page.html',
})
export class SignUpPage {
  private readonly auth = inject(AuthService);
  private readonly router = inject(Router);
  private readonly fb = inject(FormBuilder);

  protected readonly hint = PASSWORD_HINT;
  protected readonly errorMessage = signal<string | null>(null);
  protected readonly notice = signal<string | null>(null);
  protected readonly submitting = signal(false);
  /** 確認コードの送信先（送信後に 2 段階目を表示） */
  protected readonly sentTo = signal<string | null>(null);

  protected readonly emailForm = this.fb.nonNullable.group({
    email: ['', [Validators.required, Validators.email, Validators.maxLength(254)]],
  });

  protected readonly codeForm = this.fb.nonNullable.group(
    {
      code: ['', [Validators.required, Validators.pattern(/^\d{6}$/)]],
      password: ['', passwordValidators],
      passwordConfirm: ['', passwordValidators.slice(0, 1)],
    },
    { validators: sameValue('password', 'passwordConfirm') },
  );

  /** 1 段階目: 確認コードを送る */
  protected sendCode(): void {
    if (this.emailForm.invalid) {
      this.emailForm.markAllAsTouched();
      return;
    }
    this.send(this.emailForm.getRawValue().email.trim());
  }

  /** 確認コードを送り直す（前のコードは使えなくなる） */
  protected resend(): void {
    const email = this.sentTo();
    if (email) {
      this.codeForm.controls.code.reset();
      this.send(email, '確認コードを再送しました。新しいメールに記載のコードを入力してください。');
    }
  }

  /** 2 段階目: 確認コードとパスワードで登録を完了する */
  protected activate(): void {
    if (this.codeForm.invalid) {
      this.codeForm.markAllAsTouched();
      return;
    }
    const { code, password, passwordConfirm } = this.codeForm.getRawValue();
    this.submitting.set(true);
    this.errorMessage.set(null);
    this.notice.set(null);
    this.auth.activate(this.sentTo()!, code, password, passwordConfirm).subscribe({
      next: () => this.router.navigate(['/todos']),
      error: (err: HttpErrorResponse) => {
        this.submitting.set(false);
        this.errorMessage.set(toErrorMessage(err));
      },
    });
  }

  /** メールアドレスの入力からやり直す */
  protected changeEmail(): void {
    this.sentTo.set(null);
    this.errorMessage.set(null);
    this.notice.set(null);
    this.codeForm.reset();
  }

  private send(email: string, notice: string | null = null): void {
    this.submitting.set(true);
    this.errorMessage.set(null);
    this.notice.set(null);
    this.auth.register(email).subscribe({
      next: () => {
        this.submitting.set(false);
        this.sentTo.set(email);
        this.notice.set(notice);
      },
      error: (err: HttpErrorResponse) => {
        this.submitting.set(false);
        this.errorMessage.set(toErrorMessage(err));
      },
    });
  }
}
