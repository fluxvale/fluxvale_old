import { Link } from "react-router-dom";
import { LegalPage } from "@/components/layout/LegalPage";
import { BUSINESS_IDENTITY } from "@/components/layout/business-identity";

/**
 * Refund Policy — draft template.
 *
 * Critical for Merchant of Record (Dodo Payments) compliance. Tuned for the
 * credit-based model where credits are pre-purchased and consumed by usage.
 *
 * Needs lawyer review before submission to Dodo Payments.
 */
export function RefundPage() {
  return (
    <LegalPage title="Refund Policy" lastUpdated="2026-07-21">
      <p>
        This Refund Policy explains how refunds work for credits purchased on the FluxVale platform
        at {BUSINESS_IDENTITY.websiteUrl} (the &ldquo;Service&rdquo;), operated by{" "}
        {BUSINESS_IDENTITY.legalName}. All payments are processed by our Merchant of Record, Dodo
        Payments.
      </p>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">1. Credit-based model</h2>
        <p>
          FluxVale uses a credit-based pay-as-you-go model. You purchase credits in advance, and
          credits are consumed as your applications run (CPU, RAM, and storage metered per hour). A
          welcome credit balance is granted to new accounts at no cost.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">2. Welcome credits</h2>
        <p>
          Welcome credits granted at signup are free and have no cash value. They are not refundable
          and expire if the account is closed.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">
          3. Refunds for unused purchased credits
        </h2>
        <p>
          You may request a refund for <strong>unused purchased credits</strong> within{" "}
          <strong>14 days</strong> of purchase, provided:
        </p>
        <ul className="list-disc pl-6 space-y-1">
          <li>The credits have not been consumed by any application;</li>
          <li>
            Your account is in good standing and not under investigation for abuse or fraud; and
          </li>
          <li>The request is made within 14 days of the original purchase.</li>
        </ul>
        <p className="mt-3">
          Approved refunds are returned to the original payment method via Dodo Payments and may
          take 5&ndash;10 business days to appear, depending on your bank.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">4. Non-refundable items</h2>
        <p>
          The following are <strong>not</strong> eligible for refund:
        </p>
        <ul className="list-disc pl-6 space-y-1">
          <li>Credits that have already been consumed by running applications;</li>
          <li>Welcome credits (free, no cash value);</li>
          <li>Purchases older than 14 days;</li>
          <li>
            Charges resulting from applications you deployed and forgot to stop or delete (you are
            responsible for managing your running workloads); and
          </li>
          <li>
            Accounts terminated for violations of our{" "}
            <Link to="/terms" className="text-primary hover:underline">
              Terms of Service
            </Link>
            .
          </li>
        </ul>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">
          5. Service-impacting incidents
        </h2>
        <p>
          If a verified outage or Service-side incident causes your applications to fail in a way
          that consumed credits without delivering value, contact us at{" "}
          <a
            href={`mailto:${BUSINESS_IDENTITY.contactEmail}`}
            className="text-primary hover:underline"
          >
            {BUSINESS_IDENTITY.contactEmail}
          </a>
          . We will review and, at our discretion, issue service credits equal to the documented
          impact.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">6. How to request a refund</h2>
        <p>
          Email{" "}
          <a
            href={`mailto:${BUSINESS_IDENTITY.contactEmail}`}
            className="text-primary hover:underline"
          >
            {BUSINESS_IDENTITY.contactEmail}
          </a>{" "}
          with your account email, the purchase date, and the transaction ID from your receipt. We
          aim to respond within 3 business days.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">7. Chargebacks</h2>
        <p>
          If you believe a charge is incorrect, please contact us first at{" "}
          <a
            href={`mailto:${BUSINESS_IDENTITY.contactEmail}`}
            className="text-primary hover:underline"
          >
            {BUSINESS_IDENTITY.contactEmail}
          </a>{" "}
          before initiating a chargeback through your card issuer. Initiating an unfounded
          chargeback may result in account suspension pending review.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">8. Statutory rights</h2>
        <p>
          Nothing in this policy limits any statutory consumer rights you may have under the laws of
          your country of residence, including rights that cannot be excluded or limited by
          contract.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">9. Changes to this policy</h2>
        <p>
          We may update this Refund Policy from time to time. Material changes will be announced by
          email or a notice on the Service. Continued use after a change constitutes acceptance of
          the revised policy.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">10. Contact</h2>
        <p>
          Operated by {BUSINESS_IDENTITY.operatorName}, {BUSINESS_IDENTITY.country}. Questions?{" "}
          <a
            href={`mailto:${BUSINESS_IDENTITY.contactEmail}`}
            className="text-primary hover:underline"
          >
            {BUSINESS_IDENTITY.contactEmail}
          </a>
          .
        </p>
      </section>
    </LegalPage>
  );
}
