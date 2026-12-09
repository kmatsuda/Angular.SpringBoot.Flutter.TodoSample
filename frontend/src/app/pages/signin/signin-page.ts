import { Component, inject, input, signal } from '@angular/core';
import { HttpErrorResponse } from '@angular/common/http';
import { FormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { Router, RouterLink } from '@angular/router';
import { AuthService } from '../../auth/auth.service';
import { toErrorMessage } from '../../shared/http-error';

/** サインイン画面 */
@Component({
  selector: 'app-signin-page',
  imports: [ReactiveFormsModule, RouterLink],
  templateUrl: './signin-page.html',
})
export class SignInPage {
  private readonly auth = inject(AuthService);
  private readonly router = inject(Router);
  private readonly fb = inject(FormBuilder);

  /** クエリパラメーター: サインイン後に戻る画面 */
  readonly returnUrl = input<string>();
  /** クエリパラメーター: セッション切れで移動してきたとき 1 */
  readonly expired = input<string>();
  /** クエリパラメーター: 退会後に移動してきたとき 1 */
  readonly withdrawn = input<string>();

  protected readonly errorMessage = signal<string | null>(null);
  protected readonly submitting = signal(false);

  protected readonly form = this.fb.nonNullable.group({
    email: ['', [Validators.required, Validators.email]],
    password: ['', [Validators.required]],
  });

  protected submit(): void {
    if (this.form.invalid) {
      this.form.markAllAsTouched();
      return;
    }
    const { email, password } = this.form.getRawValue();
    this.submitting.set(true);
    this.errorMessage.set(null);
    this.auth.login(email, password).subscribe({
      next: () => this.router.navigateByUrl(this.safeReturnUrl()),
      error: (err: HttpErrorResponse) => {
        this.submitting.set(false);
        this.errorMessage.set(toErrorMessage(err));
      },
    });
  }

  /** 外部サイトへ飛ばされないよう、アプリ内のパスだけを戻り先にする */
  private safeReturnUrl(): string {
    const url = this.returnUrl();
    return url && url.startsWith('/') && !url.startsWith('//') ? url : '/todos';
  }
}
