import { Component, inject, signal } from '@angular/core';
import { HttpErrorResponse } from '@angular/common/http';
import { FormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { Router, RouterLink } from '@angular/router';
import { AuthService } from '../../auth/auth.service';
import { toErrorMessage } from '../../shared/http-error';

/** アカウント設定: メールアドレス変更・退会 */
@Component({
  selector: 'app-account-page',
  imports: [ReactiveFormsModule, RouterLink],
  templateUrl: './account-page.html',
})
export class AccountPage {
  private readonly auth = inject(AuthService);
  private readonly router = inject(Router);
  private readonly fb = inject(FormBuilder);

  protected readonly user = this.auth.user;

  // ---- メールアドレス変更
  protected readonly emailError = signal<string | null>(null);
  protected readonly emailSentTo = signal<string | null>(null);
  protected readonly emailSubmitting = signal(false);
  protected readonly emailForm = this.fb.nonNullable.group({
    newEmail: ['', [Validators.required, Validators.email, Validators.maxLength(254)]],
    currentPassword: ['', [Validators.required]],
  });

  // ---- 退会
  protected readonly withdrawError = signal<string | null>(null);
  protected readonly withdrawSubmitting = signal(false);
  protected readonly withdrawForm = this.fb.nonNullable.group({
    currentPassword: ['', [Validators.required]],
    agreed: [false, [Validators.requiredTrue]],
  });

  protected changeEmail(): void {
    if (this.emailForm.invalid) {
      this.emailForm.markAllAsTouched();
      return;
    }
    const { newEmail, currentPassword } = this.emailForm.getRawValue();
    this.emailSubmitting.set(true);
    this.emailError.set(null);
    this.emailSentTo.set(null);
    this.auth.requestEmailChange(newEmail, currentPassword).subscribe({
      next: () => {
        this.emailSubmitting.set(false);
        this.emailSentTo.set(newEmail.trim());
        this.emailForm.reset();
      },
      error: (err: HttpErrorResponse) => {
        this.emailSubmitting.set(false);
        this.emailError.set(toErrorMessage(err));
      },
    });
  }

  protected withdraw(): void {
    if (this.withdrawForm.invalid) {
      this.withdrawForm.markAllAsTouched();
      return;
    }
    if (!confirm('本当に退会しますか？ 登録した TODO はすべて削除され、元に戻せません。')) {
      return;
    }
    this.withdrawSubmitting.set(true);
    this.withdrawError.set(null);
    this.auth.withdraw(this.withdrawForm.getRawValue().currentPassword).subscribe({
      next: () => this.router.navigate(['/signin'], { queryParams: { withdrawn: 1 } }),
      error: (err: HttpErrorResponse) => {
        this.withdrawSubmitting.set(false);
        this.withdrawError.set(toErrorMessage(err));
      },
    });
  }
}
