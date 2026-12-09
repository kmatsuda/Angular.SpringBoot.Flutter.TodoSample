import { Component, inject, signal } from '@angular/core';
import { HttpErrorResponse } from '@angular/common/http';
import { FormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { toErrorMessage } from '../../shared/http-error';
import { PASSWORD_HINT, passwordValidators, sameValue } from '../../shared/password';
import { AuthService } from '../../auth/auth.service';

/** パスワード変更画面 */
@Component({
  selector: 'app-change-password-page',
  imports: [ReactiveFormsModule, RouterLink],
  templateUrl: './change-password-page.html',
})
export class ChangePasswordPage {
  private readonly auth = inject(AuthService);
  private readonly fb = inject(FormBuilder);

  protected readonly hint = PASSWORD_HINT;
  protected readonly user = this.auth.user;
  protected readonly errorMessage = signal<string | null>(null);
  protected readonly done = signal(false);
  protected readonly submitting = signal(false);

  protected readonly form = this.fb.nonNullable.group(
    {
      currentPassword: ['', [Validators.required]],
      newPassword: ['', passwordValidators],
      newPasswordConfirm: ['', [Validators.required]],
    },
    { validators: sameValue('newPassword', 'newPasswordConfirm') },
  );

  protected submit(): void {
    if (this.form.invalid) {
      this.form.markAllAsTouched();
      return;
    }
    const { currentPassword, newPassword, newPasswordConfirm } = this.form.getRawValue();
    this.submitting.set(true);
    this.errorMessage.set(null);
    this.done.set(false);
    this.auth.changePassword(currentPassword, newPassword, newPasswordConfirm).subscribe({
      next: () => {
        this.submitting.set(false);
        this.done.set(true);
        this.form.reset();
      },
      error: (err: HttpErrorResponse) => {
        this.submitting.set(false);
        this.errorMessage.set(toErrorMessage(err));
      },
    });
  }
}
